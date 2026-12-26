class_name Ausruestungsdaten
extends Resource
## Zwei Waffen, mit denen man in die Runde geht. Je Ausrüstung eine Datei in regeln/ausruestungen/.
## Alle zusammen stehen in waffen/ausruestungen.gd.

@export var kennung: StringName
@export var anzeigename: String
@export var beschreibung: String
## Kennungen, erst die Hauptwaffe, dann die zweite
@export var waffen: Array[StringName] = []


## Die Waffen als Nummern nach Waffenregel.WAFFEN
func nummern() -> Array[int]:
	var liste: Array[int] = []
	liste.assign(waffen.map(Waffenregel.nummer_von))
	return liste
