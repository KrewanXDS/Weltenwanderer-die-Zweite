class_name Botwerte
extends Resource
## Wie ein Bot sieht, zielt und schießt. Zahlen aus SPIELREGELN.md, Abschnitt 7.

@export_group("Sicht")
@export var sichtweite: float = 70.0
## Hinter dem Rücken bemerkt er nur, wer näher ist oder gerade auf ihn trifft.
@export var rueckenweite: float = 6.0
## Sekunden, bis er auf einen neuen Gegner reagiert
@export var reaktion: float = 0.5
## So viel schneller, wenn er beschossen wird oder schon kämpft
@export var reaktion_im_gefecht: float = 0.7
@export var hoerweite: float = 40.0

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

@export_group("Verhalten")
## Darunter zieht er sich zurück
@export var flucht: float = 30.0
## Näher geht er im Gefecht von sich aus nicht heran
@export var wunschabstand: float = 14.0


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
