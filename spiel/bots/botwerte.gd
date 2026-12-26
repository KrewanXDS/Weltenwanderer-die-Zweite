class_name Botwerte
extends Resource
## Wie ein Bot sieht, zielt, schießt und was für ein Mensch er ist. Zahlen aus SPIELREGELN.md, Abschnitt 7.
## Jeder Charakter ist eine Datei in regeln/bots/, jeder Bot eine leicht abgewandelte Kopie davon.

@export var anzeigename: String = ""

@export_group("Sicht")
@export var sichtweite: float = 70.0
## Hinter dem Rücken bemerkt er nur, wer näher ist oder gerade auf ihn trifft.
@export var rueckenweite: float = 6.0
## Sekunden, bis er auf einen neuen Gegner reagiert
@export var reaktion: float = 0.5
## So viel schneller, wenn er beschossen wird oder schon kämpft
@export var reaktion_im_gefecht: float = 0.7
## So weit hört er Schüsse, Schritte beim Sprinten und Schritte beim Gehen. Hinter Wänden hört er Schritte schlechter.
@export var hoerweite: float = 60.0
@export var hoerweite_sprint: float = 18.0
@export var hoerweite_gehen: float = 11.0
@export var hoerweite_hinter_wand: float = 0.6

@export_group("Zielen")
@export var koennen: float = 1.0
## Sekunden zum Anlegen, dazu je Meter Entfernung, höchstens für 60 m
@export var anlegen: float = 0.28
@export var anlegen_je_meter: float = 0.008
@export var drehtempo: float = 5.2
@export var feuer_ab_winkel: float = 0.14
## Zielfehler in Grad: Grundwert, Zuschlag direkt nach dem Anlegen und Anteil der Streuung
@export var fehler: float = 1.15
@export var fehler_anfang: float = 2.4
@export var fehler_abbau: float = 1.5
@export var fehler_streuung: float = 0.3
@export var fehler_laufen: float = 1.7
@export var fehler_gehen: float = 1.15
@export var fehler_geduckt: float = 0.85
@export var fehler_ziel_sprintet: float = 1.35

@export_group("Charakter")
## Wie schlecht es stehen darf, bevor er flieht
@export_range(0, 1) var mut: float = 0.5
## Rückt im Gefecht vor, statt Abstand zu halten
@export_range(0, 1) var druck: float = 0.3
## Sucht im Gefecht Deckung
@export_range(0, 1) var deckung: float = 0.5
## Bleibt nach einem Weg stehen und lauert
@export_range(0, 1) var lauer: float = 0.2
## Geht Geräuschen nach
@export_range(0, 1) var neugier: float = 0.3
## Eilt dem Team zu Hilfe
@export_range(0, 1) var hilfe: float = 0.5
## Greift von der Seite an, auch wenn er allein ist
@export var flankiert: bool = false
## Mit weniger Leben zieht er sich zurück
@export var flucht: float = 30.0
## Faktor auf den Wunschabstand
@export var weite: float = 1.0

const WUNSCHABSTAND: float = 14.0
const ANTEILE: Array[StringName] = [&"mut", &"druck", &"deckung", &"lauer", &"neugier", &"hilfe"]


## Eigene kleine Abweichungen, damit zwei Stürmische nicht gleich spielen
func abgewandelt() -> Botwerte:
	var w: Botwerte = duplicate()
	for name: StringName in ANTEILE:
		w.set(name, clampf(get(name) + randf_range(-0.1, 0.1), 0.0, 1.0))
	w.flucht *= randf_range(0.85, 1.15)
	w.weite *= randf_range(0.875, 1.125)
	w.reaktion *= randf_range(0.8, 1.2)
	w.koennen *= randf_range(0.88, 1.12)
	return w


## Näher geht er im Gefecht von sich aus nicht heran.
func wunschabstand() -> float:
	return WUNSCHABSTAND * weite


## Zielfehler in Grad, seit so vielen Sekunden im Anschlag
func zielfehler(seit: float, streuung: float, tempo: float, geduckt: bool, ziel_sprintet: bool) -> float:
	var grad: float = (fehler + fehler_anfang * exp(-fehler_abbau * seit) + fehler_streuung * streuung) / koennen
	if tempo > 3.5:
		grad *= fehler_laufen
	elif tempo > 0.5:
		grad *= fehler_gehen
	if geduckt:
		grad *= fehler_geduckt
	return grad * (fehler_ziel_sprintet if ziel_sprintet else 1.0)


## Schüsse je Feuerstoß
static func stoss(weit: float) -> int:
	if weit < 12.0:
		return randi_range(7, 13)
	return randi_range(4, 7) if weit < 38.0 else randi_range(2, 4)
