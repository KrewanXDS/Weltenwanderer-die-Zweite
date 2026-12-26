class_name Karte
extends Node3D
## Wurzel jeder Karte. Kennt Startplätze (Marker3D unter "Startplaetze", bei Teams auch "Team1" und "Team2"),
## Ziele (unter "Ziele"), Türen (unter "Tueren") und lohnende Orte für Bots (unter "Orte").

const STANDARD: String = "testhalle"
## Hier stoßen nur Körper an, Schüsse gehen hindurch.
const EBENE_GRENZE: int = 16
## Weiter weg gilt ein Ortsname nicht mehr.
const ORT_WEITE: float = 48.0

## Zum Üben: Der Munitionsvorrat wird beim Nachladen nicht kleiner.
@export var vorrat_endlos: bool = false
## Halbe Seite des Spielfelds in m, 0 = keine Grenze
@export var grenze: float = 0.0
## Höchster Ort, den man betreten darf. Darüber liegt eine unsichtbare Decke.
@export var hoechstens: float = 0.0
## Blick von oben für die Minikarte, Norden oben, Mitte = Ursprung. Ohne Bild gibt es keine Minikarte.
@export var luftbild: Texture2D
## Kantenlänge des Luftbilds in m
@export var luftbild_breite: float = 0.0
## Name -> Ort (x, z). Der nächste steht unter der Minikarte.
@export var ortsnamen: Dictionary[String, Vector2] = {}

var ziele: Array[Ziel] = []
var tueren: Array[Tuer] = []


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
	tueren.clear()
	if has_node("Ziele"):
		for kind: Node in $Ziele.get_children():
			(kind as Ziel).kennung = ziele.size()
			ziele.append(kind)
	if has_node("Tueren"):
		for kind: Node in $Tueren.get_children():
			(kind as Tuer).kennung = tueren.size()
			tueren.append(kind)
	if grenze > 0.0 and not has_node("Grenze"):
		_baue_grenze()


func startplatz(nummer: int, team: int = 0) -> Transform3D:
	var plaetze: Array[Node] = _plaetze(team).get_children()
	return (plaetze[nummer % plaetze.size()] as Marker3D).global_transform


func anzahl_startplaetze(team: int = 0) -> int:
	return _plaetze(team).get_child_count()


## Name des nächsten Orts, leer, wenn keiner in der Nähe ist
func ortsname(ort: Vector3) -> String:
	var bester: String = ""
	var weit: float = ORT_WEITE
	for name_hier: String in ortsnamen:
		var d: float = ortsnamen[name_hier].distance_to(Vector2(ort.x, ort.z))
		if d < weit:
			weit = d
			bester = name_hier
	return bester


## Nächste Tür in Reichweite, sonst null.
func tuer_bei(ort: Vector3) -> Tuer:
	var beste: Tuer = null
	var weit: float = Tuer.REICHWEITE
	for tuer: Tuer in tueren:
		var d: float = tuer.abstand(ort)
		if d < weit:
			weit = d
			beste = tuer
	return beste


## Verdeckt keine Wand und keine Tür die Linie?
func freie_sicht(von: Vector3, nach: Vector3) -> bool:
	var frage: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(von, nach, Trefferrechnung.EBENE_WELT)
	return get_world_3d().direct_space_state.intersect_ray(frage).is_empty()


func _plaetze(team: int) -> Node:
	return get_node("Team%d" % team) if team > 0 and has_node("Team%d" % team) else $Startplaetze


func _baue_grenze() -> void:
	var koerper: StaticBody3D = StaticBody3D.new()
	koerper.name = "Grenze"
	koerper.collision_layer = EBENE_GRENZE
	koerper.collision_mask = 0
	var ebenen: Array[Plane] = [Plane(Vector3.RIGHT, -grenze), Plane(Vector3.LEFT, -grenze), Plane(Vector3.BACK, -grenze), Plane(Vector3.FORWARD, -grenze)]
	if hoechstens > 0.0:
		ebenen.append(Plane(Vector3.DOWN, -hoechstens - 2.0))
	for ebene: Plane in ebenen:
		var form: CollisionShape3D = CollisionShape3D.new()
		var flaeche: WorldBoundaryShape3D = WorldBoundaryShape3D.new()
		flaeche.plane = ebene
		form.shape = flaeche
		koerper.add_child(form)
	add_child(koerper)
