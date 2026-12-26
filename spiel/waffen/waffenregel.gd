class_name Waffenregel
extends RefCounted
## Schusspause, Magazin, Nachladen und Waffenwechsel. Läuft gleich auf Server und Spieler.
## Ob ein Schuss trifft, entscheidet allein der Server (server/trefferrechnung.gd).

## Alle Waffen. Die Nummer in dieser Liste steht in Lagen und Nachrichten, neue kommen deshalb ans Ende.
const WAFFEN: Array[Waffendaten] = [
	preload("res://regeln/waffen/stechling.tres"),
	preload("res://regeln/waffen/flintbuechse.tres"),
	preload("res://regeln/waffen/wespe.tres"),
	preload("res://regeln/waffen/grenzer.tres"),
	preload("res://regeln/waffen/dreischlag.tres"),
	preload("res://regeln/waffen/donnerhahn.tres"),
	preload("res://regeln/waffen/hornisse.tres"),
	preload("res://regeln/waffen/falkenauge.tres"),
	preload("res://regeln/waffen/doppelzorn.tres"),
	preload("res://regeln/waffen/sternbrecher.tres"),
	preload("res://regeln/waffen/messer.tres"),
]
## Das Messer trägt jeder zusätzlich, immer auf dem dritten Platz.
const MESSER: int = 10
const PLATZ_MESSER: int = 2
## So lange dauert es nach dem Ziehen, bis das Messer oben ist.
const MESSER_ZIEHEN: float = 0.35
## Was das Messer in diesem Takt tut
enum Klinge { NICHTS, HOLT_AUS, TRIFFT }
const TASTEN: Array[Eingabe.Taste] = [Eingabe.Taste.PLATZ_1, Eingabe.Taste.PLATZ_2, Eingabe.Taste.PLATZ_3]
## Sturm: AR-556 und P9
const STANDARD: Array[int] = [3, 0]
## Mit Patronen im Magazin entfällt das Durchladen.
const TAKTISCH: float = 0.82
## Hier gibt es kein Durchladen, das entfallen könnte.
const IMMER_GLEICH: Array[StringName] = [&"einzeln", &"trommel", &"kipplauf"]
const STREUUNG_ZIELEN: float = 0.35
const STREUUNG_FERNROHR: float = 0.01
const STREUUNG_BEWEGT: float = 1.6
const STREUUNG_LUFT: float = 2.5
const STREUUNG_HALTUNG: Dictionary[Bewegung.Haltung, float] = {
	Bewegung.Haltung.STEHEN: 1.0, Bewegung.Haltung.DUCKEN: 0.75, Bewegung.Haltung.LIEGEN: 0.55
}
const RUECKSTOSS_HALTUNG: Dictionary[Bewegung.Haltung, float] = {
	Bewegung.Haltung.STEHEN: 1.0, Bewegung.Haltung.DUCKEN: 0.75, Bewegung.Haltung.LIEGEN: 0.5
}

## Nummern der getragenen Waffen, je Platz eine, zuletzt das Messer
var traegt: Array[int] = []
## Platz der Waffe in der Hand
var platz: int = 0
## Alles Weitere zählt je Platz
var magazine: Array[int] = []
var vorraete: Array[int] = []
## Restzeit bis zum nächsten Schuss
var pausen: Array[float] = []
## Restzeit des Nachladens, 0 = lädt nicht
var laden_rest: float = 0.0
var laden_dauer: float = 0.0
## Zählt jeden Schuss und jeden Angriff mit dem Messer. Zusammen mit dem Startwert ergibt sie die Streuung.
var schussnummer: int = 0
## So viele Schüsse des laufenden Feuerstoßes kommen noch von selbst.
var salve_rest: int = 0
var zielt: bool = false
## Was das Messer in diesem Takt tut
var klinge: Klinge = Klinge.NICHTS
## Der laufende oder letzte Angriff ist ein Stich, sonst ein Hieb.
var sticht: bool = false
## Zeit, bis der laufende Angriff trifft, 0 = keiner
var treffer_in: float = 0.0
## In der Testhalle geht der Vorrat nie aus. Steht in der Karte, nicht im verschickten Zustand.
var vorrat_endlos: bool = false


func _init(ausruestung: Array[int] = STANDARD) -> void:
	traegt = ausruestung.duplicate()
	traegt.append(MESSER)
	for nr: int in traegt:
		magazine.append(WAFFEN[nr].magazin)
		vorraete.append(WAFFEN[nr].vorrat)
		pausen.append(0.0)


## Nummer zu einer Kennung, -1 = gibt es nicht
static func nummer_von(kennung: StringName) -> int:
	return WAFFEN.find_custom(func(w: Waffendaten) -> bool: return w.kennung == kennung)


## Nummer der Waffe in der Hand
func nummer() -> int:
	return traegt[platz]


func waffe() -> Waffendaten:
	return WAFFEN[traegt[platz]]


func laedt() -> bool:
	return laden_rest > 0.0


## Patrone für Patrone. Ein Schuss bricht das ab.
func laedt_einzeln() -> bool:
	return laedt() and waffe().ladeart == &"einzeln"


## Muss vor der Bewegung laufen: Zielen und Nachladen bremsen den Spieler.
func bereite_vor(e: Eingabe, zustand: Bewegungszustand) -> void:
	for i: int in traegt.size():
		if e.hat(TASTEN[i]) and i != platz:
			_beende_salve()
			platz = i
			laden_rest = 0.0
			treffer_in = 0.0
			if waffe().ist_nahkampf():
				pausen[i] = maxf(pausen[i], MESSER_ZIEHEN)
	if e.hat(Eingabe.Taste.NACHLADEN):
		beginne_nachladen()
	zielt = e.hat(Eingabe.Taste.ZIELEN) and not waffe().ist_nahkampf() and not laedt() and not zustand.rutscht and not zustand.klettert


## Nach der Bewegung. Wahr, wenn in diesem Takt ein Schuss fällt.
func schritt(e: Eingabe, zustand: Bewegungszustand, dt: float) -> bool:
	for i: int in pausen.size():
		# Der Rest unter null bleibt einen Takt stehen, damit Dauerfeuer im Mittel genau stimmt
		pausen[i] = pausen[i] - dt if pausen[i] > 0.0 else 0.0
	klinge = Klinge.NICHTS
	if waffe().ist_nahkampf():
		_fuehre_messer(e, zustand, dt)
		return false
	if laedt_einzeln() and e.hat(Eingabe.Taste.FEUER_NEU) and magazine[platz] > 0:
		laden_rest = 0.0
	if laedt():
		laden_rest = maxf(0.0, laden_rest - dt)
		if laden_rest == 0.0:
			_fuelle_magazin()
		return false
	if zustand.klettert:
		_beende_salve()
	var druckt: bool = e.hat(Eingabe.Taste.FEUER) or e.hat(Eingabe.Taste.FEUER_NEU) if waffe().dauerfeuer else salve_rest > 0 or e.hat(Eingabe.Taste.FEUER_NEU)
	if not druckt or zustand.klettert or pausen[platz] > 0.00001:
		return false
	if magazine[platz] <= 0:
		salve_rest = 0
		beginne_nachladen()
		return false
	magazine[platz] -= 1
	salve_rest = (salve_rest if salve_rest > 0 else waffe().salve) - 1
	pausen[platz] += waffe().salvenpause if salve_rest > 0 else waffe().pause()
	schussnummer += 1
	return true


## Bricht ein Feuerstoß ab, gilt trotzdem die volle Pause. Sonst schösse man mit schnellem Wechseln schneller.
func _beende_salve() -> void:
	if salve_rest > 0:
		salve_rest = 0
		pausen[platz] = waffe().pause()

## Gehaltene Tasten wiederholen den Angriff. Getroffen wird erst etwas nach dem Ausholen.
func _fuehre_messer(e: Eingabe, zustand: Bewegungszustand, dt: float) -> void:
	if treffer_in > 0.0:
		treffer_in = maxf(0.0, treffer_in - dt)
		if treffer_in < 0.00001:
			treffer_in = 0.0
			klinge = Klinge.TRIFFT
		return
	var will_stechen: bool = e.hat(Eingabe.Taste.ZIELEN)
	if not (will_stechen or e.hat(Eingabe.Taste.FEUER) or e.hat(Eingabe.Taste.FEUER_NEU)) or zustand.klettert or pausen[platz] > 0.00001:
		return
	sticht = will_stechen
	treffer_in = waffe().schlag(sticht).treffer_nach
	pausen[platz] += waffe().schlag(sticht).pause
	schussnummer += 1
	klinge = Klinge.HOLT_AUS


## So viel schneller läuft man mit der Waffe in der Hand. Im Liegen bringt sie nichts.
func tempo(zustand: Bewegungszustand) -> float:
	return waffe().tempo if zustand.echte_haltung() != Bewegung.Haltung.LIEGEN else 1.0


func beginne_nachladen() -> void:
	if laedt() or magazine[platz] >= waffe().magazin or vorraete[platz] <= 0:
		return
	_beende_salve()
	laden_dauer = waffe().nachladen * (TAKTISCH if magazine[platz] > 0 and not waffe().ladeart in IMMER_GLEICH else 1.0)
	laden_rest = laden_dauer


func _fuelle_magazin() -> void:
	var einzeln: bool = waffe().ladeart == &"einzeln"
	var anzahl: int = mini(1 if einzeln else waffe().magazin - magazine[platz], vorraete[platz])
	magazine[platz] += anzahl
	if not vorrat_endlos:
		vorraete[platz] -= anzahl
	if einzeln:
		beginne_nachladen()


## Halber Kegelwinkel in Grad für den nächsten Schuss.
func streuwinkel(zustand: Bewegungszustand) -> float:
	var winkel: float = waffe().streuung * STREUUNG_HALTUNG[zustand.echte_haltung()]
	if zielt:
		winkel *= STREUUNG_FERNROHR if waffe().fernrohr else STREUUNG_ZIELEN
	if zustand.laeuft:
		winkel *= STREUUNG_BEWEGT
	if not zustand.am_boden:
		winkel *= STREUUNG_LUFT
	return winkel


func rueckstoss(zustand: Bewegungszustand) -> float:
	return waffe().rueckstoss * RUECKSTOSS_HALTUNG[zustand.echte_haltung()]


## Richtung eines Schusses: gleichmäßig verteilt im Kegel. Gleicher Startwert und gleiche Nummer
## ergeben überall dieselbe Richtung, so stimmt die Leuchtspur mit dem Schuss des Servers überein.
## kugel zählt bei Schrot die Körner eines Schusses.
static func schussrichtung(blick: Basis, winkel: float, startwert: int, nummer: int, kugel: int = 0) -> Vector3:
	var zufall: RandomNumberGenerator = RandomNumberGenerator.new()
	zufall.seed = hash(Vector3i(startwert, nummer, kugel))
	var kreis: float = zufall.randf() * TAU
	var weit: float = sqrt(zufall.randf()) * deg_to_rad(winkel)
	return (-blick.z + (blick.x * cos(kreis) + blick.y * sin(kreis)) * weit).normalized()


func packe() -> Array:
	return [platz, magazine, vorraete, pausen, laden_rest, laden_dauer, schussnummer, zielt, traegt, salve_rest, sticht, treffer_in].duplicate(true)


func entpacke(werte: Array) -> void:
	platz = werte[0]
	magazine.assign(werte[1])
	vorraete.assign(werte[2])
	pausen.assign(werte[3])
	laden_rest = werte[4]
	laden_dauer = werte[5]
	schussnummer = werte[6]
	zielt = werte[7]
	traegt.assign(werte[8])
	salve_rest = werte[9]
	sticht = werte[10]
	treffer_in = werte[11]
