class_name Klang
extends RefCounted
## Spielt Klänge aus assets/klaenge. Gibt es mehrere Fassungen (name_1, name_2 …), wird gewechselt.
## Es kommen nur Klänge aus dem alten Weltenwanderer ins Spiel, mit den Lautstärken von dort.

const ORDNER: String = "res://assets/klaenge/"
## Lautstärkegruppen, jede mit eigenem Regler. Die Einteilung stammt aus src/game/sound.js.
const SCHUESSE: StringName = &"Schuesse"
## Alles, was von einem Ort in der Welt kommt: Schritte, Türen, Nachladen anderer
const UMGEBUNG: StringName = &"Umgebung"
## Eigene Aktionen, Trefferzeichen und Menü
const EIGENES: StringName = &"Eigenes"
## Lautstärken des alten Spiels für Aufnahmen. Gerechnete Klänge haben ihre schon in der Datei.
const LAUT: Dictionary[StringName, float] = {
	&"stechling": 0.5, &"flintbuechse": 0.9, &"wespe": 0.35, &"grenzer": 0.55, &"dreischlag": 0.62, &"donnerhahn": 0.8,
	&"hornisse": 0.55, &"falkenauge": 1.0, &"doppelzorn": 0.95, &"sternbrecher": 0.4,
	&"treffer_leben": 0.48, &"treffer_kopf": 0.5, &"treffer_kill": 0.85, &"stahl": 0.85, &"tuer_auf": 0.14, &"tuer_zu": 0.14,
}
## So weit weg ist ein Klang halb so laut. Wie im alten Spiel: Schüsse 25 m, Nachladen 6 m, Messer 5 m, Türen 9 m, Schritte 8 m im Lauf.
const WEITE_SCHUSS: float = 25.0
const WEITE_LADEN: float = 6.0
const WEITE_MESSER: float = 5.0
const WEITE_TUER: float = 9.0
const WEITE_SCHRITT: float = 8.0
## Nur die Richtung zählt, nicht die Entfernung
const WEITE_ENDLOS: float = INF
## Zwischen diesen Entfernungen blendet ein Schuss von der nahen in die ferne Aufnahme (name_fern) über.
const FERN_AB: float = 40.0
const FERN_GANZ: float = 120.0
const SCHALL: float = 343.0

static var _fassungen: Dictionary[StringName, Array] = {}
static var _letzte: Dictionary[StringName, int] = {}


## Eigene Geräusche, ohne Richtung
static func spiele(name: StringName, bei: Node, lautstaerke: float = 0.0, streuung: float = 0.03, bus: StringName = EIGENES) -> void:
	var spieler: AudioStreamPlayer = AudioStreamPlayer.new()
	spieler.stream = _waehle(name)
	spieler.volume_db = lautstaerke + linear_to_db(LAUT.get(name, 1.0))
	spieler.pitch_scale = randf_range(1.0 - streuung, 1.0 + streuung)
	spieler.bus = bus
	spieler.finished.connect(spieler.queue_free)
	bei.add_child(spieler)
	spieler.play()


static func spiele_am_ort(name: StringName, ort: Vector3, bei: Node, lautstaerke: float = 0.0, weite: float = WEITE_SCHUSS, bus: StringName = UMGEBUNG) -> void:
	var kamera: Camera3D = bei.get_viewport().get_camera_3d()
	var weit: float = kamera.global_position.distance_to(ort) if kamera != null else 0.0
	var laut: float = db_to_linear(lautstaerke) * LAUT.get(name, 1.0) * abfall(weit, weite)
	var hoehe: float = randf_range(0.97, 1.03)
	var fern: float = clampf((weit - FERN_AB) / (FERN_GANZ - FERN_AB), 0.0, 1.0) if _hat_ferne(name) else 0.0
	if fern < 1.0:
		_stelle_auf(_waehle(name), ort, bei, laut * cos(fern * PI / 2.0), hoehe, weit, bus)
	if fern > 0.0:
		_stelle_auf(load(_pfad_fern(name)), ort, bei, laut * sin(fern * PI / 2.0), hoehe, weit, bus)


## Lautstärke nach Entfernung wie im alten Spiel
static func abfall(weit: float, weite: float) -> float:
	return 1.0 / (1.0 + weit / weite)


static func _stelle_auf(ton: AudioStream, ort: Vector3, bei: Node, laut: float, hoehe: float, weit: float, bus: StringName) -> void:
	# Leiser ist nicht zu hören
	if laut < 0.002:
		return
	var spieler: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	spieler.stream = ton
	spieler.volume_db = linear_to_db(laut)
	spieler.pitch_scale = hoehe
	spieler.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	spieler.bus = bus
	spieler.finished.connect(spieler.queue_free)
	bei.add_child(spieler)
	spieler.global_position = ort
	# Schall braucht Zeit
	if weit > 8.0:
		bei.get_tree().create_timer(minf(weit / SCHALL, 2.5)).timeout.connect(spieler.play)
	else:
		spieler.play()


static func _pfad_fern(name: StringName) -> String:
	return "%s%s_fern.wav" % [ORDNER, name]


static func _hat_ferne(name: StringName) -> bool:
	return ResourceLoader.exists(_pfad_fern(name))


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
