class_name Ausruestungsdaten
extends Resource
## Zwei Waffen, mit denen man in die Runde geht. Je Ausrüstung eine Datei in regeln/ausruestungen/.
## Verschickt wird nur die Nummer in ALLE, so kann niemand etwas anderes mitbringen.

## Die ersten fünf stammen aus dem alten Spiel. Mit den letzten drei ist jede Waffe zu haben.
const ALLE: Array[Ausruestungsdaten] = [
	preload("res://regeln/ausruestungen/sturm.tres"),
	preload("res://regeln/ausruestungen/stoss.tres"),
	preload("res://regeln/ausruestungen/flinte.tres"),
	preload("res://regeln/ausruestungen/schuetze.tres"),
	preload("res://regeln/ausruestungen/schwer.tres"),
	preload("res://regeln/ausruestungen/fernrohr.tres"),
	preload("res://regeln/ausruestungen/jaeger.tres"),
	preload("res://regeln/ausruestungen/prototyp.tres"),
]

@export var kennung: StringName
@export var anzeigename: String
@export var beschreibung: String
## Kennungen, erst die Hauptwaffe, dann die zweite
@export var waffen: Array[StringName] = []


## Nummer in ALLE, unbekannte Kennungen ergeben die erste Ausrüstung.
static func nummer_von(kennung_gesucht: StringName) -> int:
	for i: int in ALLE.size():
		if ALLE[i].kennung == kennung_gesucht:
			return i
	return 0
