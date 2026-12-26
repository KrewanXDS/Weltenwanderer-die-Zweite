class_name Spielart
extends Resource
## Regeln einer Spielart aus SPIELREGELN.md, Abschnitt 6. Je Spielart eine Datei in regeln/modi/.

const FREI: StringName = &"frei"
const DUELL: StringName = &"duell"
const TDM: StringName = &"tdm"
const DM: StringName = &"dm"
const ALLE: Array[StringName] = [FREI, TDM, DM, DUELL]

@export var kennung: StringName
@export var anzeigename: String
@export var beschreibung: String
## Wer so viele Abschüsse hat, gewinnt. 0 = kein Ziel.
@export var abschuesse: int = 0
## Dauer in Sekunden, 0 = ohne Ende.
@export var dauer: int = 0
## Lohnt sich auch ohne Mitspieler
@export var allein: bool = false
## 0 = jeder gegen jeden, 2 = Team gegen Team
@export var teams: int = 0
## So viele spielen immer mit, Bots füllen auf. 0 = nur Menschen.
@export var plaetze: int = 0
## Sekunden bis zum Startsignal, nachdem alle geladen haben
@export var vorlauf: int = 0
## Am Ende: so lange steht groß da, wer gewonnen hat, danach so lange die Tabelle. In Sekunden.
@export var ehrung: int = 0
@export var tabelle: int = 10


## null, wenn es die Spielart nicht gibt
static func finde(id: String) -> Spielart:
	return load("res://regeln/modi/%s.tres" % id) if ALLE.has(StringName(id)) else null


## Reihenfolge in der Tabelle: mehr Abschüsse, dann weniger Tode.
static func vor(a: Array, b: Array) -> bool:
	if a[Teilnehmer.Spalte.ABSCHUESSE] != b[Teilnehmer.Spalte.ABSCHUESSE]:
		return a[Teilnehmer.Spalte.ABSCHUESSE] > b[Teilnehmer.Spalte.ABSCHUESSE]
	return a[Teilnehmer.Spalte.TODE] < b[Teilnehmer.Spalte.TODE]


## Team mit den meisten Punkten, 0 bei Gleichstand.
static func siegerteam(punkte: Array) -> int:
	return 0 if punkte[0] == punkte[1] else 1 if punkte[0] > punkte[1] else 2


## Platznummer des Siegers, 0 bei Gleichstand oder ohne einen einzigen Abschuss.
static func sieger(leute: Array) -> int:
	if leute.is_empty():
		return 0
	var liste: Array = leute.duplicate()
	liste.sort_custom(vor)
	if liste[0][Teilnehmer.Spalte.ABSCHUESSE] == 0 or (liste.size() > 1 and not vor(liste[0], liste[1])):
		return 0
	return liste[0][Teilnehmer.Spalte.NR]
