class_name Teilnehmer
extends RefCounted
## Alles, was der Server über einen Mitspieler weiß. Körper und Leben gibt es erst, wenn er die Runde betritt.

## Spalten der Liste, die der Server an alle schickt
enum Spalte { NR, NAME, ABSCHUESSE, TODE, LAUFZEIT, BEREIT, DRIN, WAFFE, TEAM, WUNSCH, BOT }

const LEBEN: float = 100.0
## Eingaben, die der Server ansammelt, bevor er sie abspielt. Fängt schwankende Laufzeiten ab.
const PUFFER: int = 2
const NAME_LAENGE: int = 16

var kennung: int
## Platznummer in der Runde, ab 1. So heißt der Teilnehmer in allen Nachrichten.
var nr: int
var name: String
var gastgeber: bool = false
## Im Lager bereit gemeldet
var bereit: bool = false
## Nummern der Waffen, die er dabei hat
var traegt: Array[int] = Waffenregel.STANDARD.duplicate()
## Platz der Waffe, mit der in der Hand jedes Leben beginnt
var waffe: int = 0
## Gehört zur laufenden Runde, auch wenn er noch lädt. Wer nur im Lager steht, zählt nicht.
var eingeteilt: bool = false
## 1 oder 2, solange er in einer Runde mit Teams steht, sonst 0
var team: int = 0
## Im Lager gewählte Seite, 0 = dort, wo die anderen Menschen sind
var teamwunsch: int = 0
## Steuert den Körper, wenn kein Mensch dahintersteht, sonst null
var bot: Bot
var abschuesse: int = 0
var tode: int = 0
## Zahlen für die Auswertung am Rundenende
var werte: Rundenwerte = Rundenwerte.new()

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


func zeile() -> Array:
	return [nr, name, abschuesse, tode, Netz.laufzeit(kennung) if bot == null else 0, bereit, ist_drin(), traegt[waffe], team, teamwunsch, bot != null]


## Zurück ins Lager. Der nächste Einstieg beginnt von vorn, auch die Nummern der Eingaben.
func verlasse_runde() -> void:
	if spieler != null:
		spieler.queue_free()
		spieler = null
	team = 0
	eingeteilt = false
	leben = 0.0
	wieder_ab = 0
	schutz_bis = 0
	heilt_ab = 0
	letzte_nummer = 0
	verlauf.leere()
	_wartend.clear()
	_sammelt = true
	_guthaben = 2.0


## Nummern nach Waffenregel.WAFFEN. Gilt ab dem nächsten Einstieg.
func waehle_waffen(haupt: Variant, pistole: Variant, platz: Variant) -> void:
	if Warenliste.ist_erlaubt(haupt, pistole):
		traegt = [haupt, pistole]
	waehle_waffe(platz)


func waehle_waffe(platz: Variant) -> void:
	if platz is int and platz >= 0 and platz < traegt.size():
		waffe = platz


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
