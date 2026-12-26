class_name Waffenregel
extends RefCounted
## Schusspause, Magazin, Nachladen und Waffenwechsel. Läuft gleich auf Server und Spieler.
## Ob ein Schuss trifft, entscheidet allein der Server (server/trefferrechnung.gd).

const WAFFEN: Array[Waffendaten] = [
	preload("res://regeln/waffen/grenzer.tres"),
	preload("res://regeln/waffen/stechling.tres"),
]
## Mit Patronen im Magazin entfällt das Durchladen.
const TAKTISCH: float = 0.82
const STREUUNG_ZIELEN: float = 0.35
const STREUUNG_BEWEGT: float = 1.6
const STREUUNG_LUFT: float = 2.5
const STREUUNG_HALTUNG: Dictionary[Bewegung.Haltung, float] = {
	Bewegung.Haltung.STEHEN: 1.0, Bewegung.Haltung.DUCKEN: 0.75, Bewegung.Haltung.LIEGEN: 0.55
}
const RUECKSTOSS_HALTUNG: Dictionary[Bewegung.Haltung, float] = {
	Bewegung.Haltung.STEHEN: 1.0, Bewegung.Haltung.DUCKEN: 0.75, Bewegung.Haltung.LIEGEN: 0.5
}

var platz: int = 0
var magazine: Array[int] = []
var vorraete: Array[int] = []
## Restzeit bis zum nächsten Schuss, je Waffe
var pausen: Array[float] = []
## Restzeit des Nachladens, 0 = lädt nicht
var laden_rest: float = 0.0
var laden_dauer: float = 0.0
## Zählt jeden Schuss. Zusammen mit dem Startwert ergibt sie die Streuung.
var schussnummer: int = 0
var zielt: bool = false
## In der Testhalle geht der Vorrat nie aus. Steht in der Karte, nicht im verschickten Zustand.
var vorrat_endlos: bool = false


func _init() -> void:
	for waffe: Waffendaten in WAFFEN:
		magazine.append(waffe.magazin)
		vorraete.append(waffe.vorrat)
		pausen.append(0.0)


func waffe() -> Waffendaten:
	return WAFFEN[platz]


func laedt() -> bool:
	return laden_rest > 0.0


## Muss vor der Bewegung laufen: Zielen und Nachladen bremsen den Spieler.
func bereite_vor(e: Eingabe, zustand: Bewegungszustand) -> void:
	for i: int in 2:
		if e.hat(Eingabe.Taste.PLATZ_1 if i == 0 else Eingabe.Taste.PLATZ_2) and i != platz:
			platz = i
			laden_rest = 0.0
	if e.hat(Eingabe.Taste.NACHLADEN):
		beginne_nachladen()
	zielt = e.hat(Eingabe.Taste.ZIELEN) and not laedt() and not zustand.rutscht and not zustand.klettert


## Nach der Bewegung. Wahr, wenn in diesem Takt ein Schuss fällt.
func schritt(e: Eingabe, zustand: Bewegungszustand, dt: float) -> bool:
	for i: int in pausen.size():
		# Der Rest unter null bleibt einen Takt stehen, damit Dauerfeuer im Mittel genau stimmt
		pausen[i] = pausen[i] - dt if pausen[i] > 0.0 else 0.0
	if laedt():
		laden_rest = maxf(0.0, laden_rest - dt)
		if laden_rest == 0.0:
			_fuelle_magazin()
		return false
	var druckt: bool = e.hat(Eingabe.Taste.FEUER) or e.hat(Eingabe.Taste.FEUER_NEU) if waffe().dauerfeuer else e.hat(Eingabe.Taste.FEUER_NEU)
	if not druckt or zustand.klettert or pausen[platz] > 0.00001:
		return false
	if magazine[platz] <= 0:
		beginne_nachladen()
		return false
	magazine[platz] -= 1
	pausen[platz] += waffe().pause()
	schussnummer += 1
	return true


func beginne_nachladen() -> void:
	if laedt() or magazine[platz] >= waffe().magazin or vorraete[platz] <= 0:
		return
	laden_dauer = waffe().nachladen * (TAKTISCH if magazine[platz] > 0 else 1.0)
	laden_rest = laden_dauer


func _fuelle_magazin() -> void:
	var anzahl: int = mini(waffe().magazin - magazine[platz], vorraete[platz])
	magazine[platz] += anzahl
	if not vorrat_endlos:
		vorraete[platz] -= anzahl


## Halber Kegelwinkel in Grad für den nächsten Schuss.
func streuwinkel(zustand: Bewegungszustand) -> float:
	var winkel: float = waffe().streuung * STREUUNG_HALTUNG[zustand.echte_haltung()]
	if zielt:
		winkel *= STREUUNG_ZIELEN
	if zustand.laeuft:
		winkel *= STREUUNG_BEWEGT
	if not zustand.am_boden:
		winkel *= STREUUNG_LUFT
	return winkel


func rueckstoss(zustand: Bewegungszustand) -> float:
	return waffe().rueckstoss * RUECKSTOSS_HALTUNG[zustand.echte_haltung()]


## Richtung eines Schusses: gleichmäßig verteilt im Kegel. Gleicher Startwert und gleiche Nummer
## ergeben überall dieselbe Richtung, so stimmt die Leuchtspur mit dem Schuss des Servers überein.
static func schussrichtung(blick: Basis, winkel: float, startwert: int, nummer: int) -> Vector3:
	var zufall: RandomNumberGenerator = RandomNumberGenerator.new()
	zufall.seed = hash(Vector2i(startwert, nummer))
	var kreis: float = zufall.randf() * TAU
	var weit: float = sqrt(zufall.randf()) * deg_to_rad(winkel)
	return (-blick.z + (blick.x * cos(kreis) + blick.y * sin(kreis)) * weit).normalized()


func packe() -> Array:
	return [platz, magazine, vorraete, pausen, laden_rest, laden_dauer, schussnummer, zielt].duplicate(true)


func entpacke(werte: Array) -> void:
	platz = werte[0]
	magazine.assign(werte[1])
	vorraete.assign(werte[2])
	pausen.assign(werte[3])
	laden_rest = werte[4]
	laden_dauer = werte[5]
	schussnummer = werte[6]
	zielt = werte[7]
