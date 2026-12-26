class_name Klang
extends RefCounted
## Spielt Klänge aus assets/klaenge. Gibt es mehrere Fassungen (name_1, name_2 …), wird gewechselt.

const ORDNER: String = "res://assets/klaenge/"
const BUS: StringName = &"Raum"
## Ohne Hall, für Rückmeldungen der Anzeige
const BUS_TROCKEN: StringName = &"Master"

static var _fassungen: Dictionary[StringName, Array] = {}
static var _letzte: Dictionary[StringName, int] = {}


## Eigene Geräusche, ohne Richtung
static func spiele(name: StringName, bei: Node, lautstaerke: float = 0.0, streuung: float = 0.04, bus: StringName = BUS) -> void:
	var spieler: AudioStreamPlayer = AudioStreamPlayer.new()
	spieler.stream = _waehle(name)
	spieler.volume_db = lautstaerke
	spieler.pitch_scale = randf_range(1.0 - streuung, 1.0 + streuung)
	spieler.bus = bus
	spieler.finished.connect(spieler.queue_free)
	bei.add_child(spieler)
	spieler.play()


static func spiele_am_ort(name: StringName, ort: Vector3, bei: Node, lautstaerke: float = 0.0) -> void:
	var spieler: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	spieler.stream = _waehle(name)
	spieler.volume_db = lautstaerke
	spieler.pitch_scale = randf_range(0.95, 1.05)
	spieler.unit_size = 14.0
	spieler.bus = BUS
	spieler.finished.connect(spieler.queue_free)
	bei.add_child(spieler)
	spieler.global_position = ort
	# Schall braucht Zeit: 340 m je Sekunde
	var kamera: Camera3D = bei.get_viewport().get_camera_3d()
	var weit: float = kamera.global_position.distance_to(ort) if kamera != null else 0.0
	if weit > 8.0:
		bei.get_tree().create_timer(weit / 340.0).timeout.connect(spieler.play)
	else:
		spieler.play()


static func _waehle(name: StringName) -> AudioStream:
	if not _fassungen.has(name):
		_fassungen[name] = _suche(name)
	var liste: Array = _fassungen[name]
	if liste.size() < 2:
		return liste[0] if not liste.is_empty() else null
	var neu: int = (_letzte.get(name, 0) + randi_range(1, liste.size() - 1)) % liste.size()
	_letzte[name] = neu
	return liste[neu]


static func _suche(name: StringName) -> Array:
	var liste: Array = []
	for endung: String in ["wav", "mp3"]:
		if ResourceLoader.exists("%s%s.%s" % [ORDNER, name, endung]):
			return [load("%s%s.%s" % [ORDNER, name, endung])]
		var i: int = 1
		while ResourceLoader.exists("%s%s_%d.%s" % [ORDNER, name, i, endung]):
			liste.append(load("%s%s_%d.%s" % [ORDNER, name, i, endung]))
			i += 1
	if liste.is_empty():
		push_error("Den Klang '%s' gibt es nicht." % name)
	return liste
