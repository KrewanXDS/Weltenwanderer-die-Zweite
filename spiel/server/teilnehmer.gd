class_name Teilnehmer
extends RefCounted
## Alles, was der Server über einen Mitspieler weiß. Körper und Leben gibt es erst, wenn er die Runde betritt.

const LEBEN: float = 100.0
## Eingaben, die der Server ansammelt, bevor er sie abspielt. Fängt schwankende Laufzeiten ab.
const PUFFER: int = 2
const NAME_LAENGE: int = 16

var kennung: int
## Platznummer in der Runde, ab 1. So heißt der Teilnehmer in allen Nachrichten.
var nr: int
var name: String
var gastgeber: bool = false
var abschuesse: int = 0
var tode: int = 0

var spieler: Spieler
var startwert: int = randi()
var leben: float = 0.0
## Zählt die Einstiege. Damit erkennt der Spieler Stände aus einem früheren Leben.
var einstieg: int = 0
## Takte, zu denen etwas endet oder beginnt
var wieder_ab: int = 0
var schutz_bis: int = 0
var heilt_ab: int = 0
var verlauf: Lagenverlauf = Lagenverlauf.new()

var letzte_nummer: int = 0

var _wartend: Array[Eingabe] = []
var _sammelt: bool = true
## Ein Takt Zeit ergibt eine erlaubte Eingabe. So läuft niemand schneller, der mehr schickt.
var _guthaben: float = 2.0

## So viele Takte darf ein Spieler nach einer Stockung höchstens nachholen.
const HOECHSTENS_NACHHOLEN: int = 12


func ist_drin() -> bool:
	return spieler != null


func lebt() -> bool:
	return leben > 0.0


func merke(eingaben: Array[Eingabe]) -> void:
	for e: Eingabe in eingaben:
		var neueste: int = _wartend.back().nummer if not _wartend.is_empty() else letzte_nummer
		if e.nummer > neueste and _wartend.size() < HOECHSTENS_NACHHOLEN * 2:
			_wartend.append(e)


## Eingaben für diesen Takt: meistens eine. Stauen sie sich, werden es mehr, fehlen sie, wird neu gesammelt.
func naechste() -> Array[Eingabe]:
	_guthaben = minf(_guthaben + 1.0, HOECHSTENS_NACHHOLEN)
	var fertig: Array[Eingabe] = []
	if _wartend.is_empty():
		_sammelt = true
	if _sammelt and _wartend.size() < PUFFER:
		return fertig
	_sammelt = false
	var anzahl: int = 1
	if _wartend.size() > PUFFER * 2:
		anzahl = 2 if _wartend.size() < HOECHSTENS_NACHHOLEN else 3
	while anzahl > 0 and _guthaben >= 1.0:
		anzahl -= 1
		_guthaben -= 1.0
		var e: Eingabe = _wartend.pop_front()
		letzte_nummer = e.nummer
		fertig.append(e)
	return fertig


## Eingaben eines Ausgeschiedenen zählen nicht.
func verwirf_eingaben() -> void:
	if not _wartend.is_empty():
		letzte_nummer = _wartend.back().nummer
		_wartend.clear()
	_sammelt = true


## Namen kommen von fremden Rechnern: nur sichtbare Zeichen, begrenzte Länge, nie leer.
static func saeubere_namen(roh: Variant) -> String:
	var text: String = roh if roh is String else ""
	var sauber: String = ""
	for zeichen: String in text.left(200):
		var z: int = zeichen.unicode_at(0)
		if z >= 32 and z != 127 and not (z >= 0x80 and z < 0xA0) and not (z >= 0x200B and z <= 0x202E) and not (z >= 0x2060 and z <= 0x206F):
			sauber += zeichen
	sauber = sauber.strip_edges().left(NAME_LAENGE).strip_edges()
	return sauber if not sauber.is_empty() else "Spieler"
