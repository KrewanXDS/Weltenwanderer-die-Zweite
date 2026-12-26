class_name Karte
extends Node3D
## Wurzel jeder Karte. Kennt Startplätze (Marker3D unter "Startplaetze") und Ziele (unter "Ziele").

const STANDARD: String = "testhalle"

## Zum Üben: Der Munitionsvorrat wird beim Nachladen nicht kleiner.
@export var vorrat_endlos: bool = false

var ziele: Array[Ziel] = []


## Lädt karten/<id>/<id>.tscn. Unbekannte Namen ergeben null.
static func lade(id: String) -> Karte:
	var name_sicher: String = STANDARD if id.is_empty() else id
	if not name_sicher.is_valid_identifier() or not ResourceLoader.exists(pfad(name_sicher)):
		printerr("Die Karte '%s' gibt es nicht." % id)
		return null
	return (load(pfad(name_sicher)) as PackedScene).instantiate() as Karte


static func pfad(id: String) -> String:
	return "res://karten/%s/%s.tscn" % [id, id]


func _enter_tree() -> void:
	ziele.clear()
	if has_node("Ziele"):
		for kind: Node in $Ziele.get_children():
			(kind as Ziel).kennung = ziele.size()
			ziele.append(kind)


func startplatz(nummer: int) -> Transform3D:
	var plaetze: Array[Node] = $Startplaetze.get_children()
	return (plaetze[nummer % plaetze.size()] as Marker3D).global_transform


func anzahl_startplaetze() -> int:
	return $Startplaetze.get_child_count()
