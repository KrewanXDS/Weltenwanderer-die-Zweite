class_name Mitspieler
extends Node3D
## Ein anderer Teilnehmer beim Spieler: sammelt seine Lagen vom Server, zeigt sie 100 ms später weich
## und spielt seine Schüsse und Geräusche.

signal hat_geschossen(wer: Mitspieler, schuss: Dictionary)

const FIGUR: PackedScene = preload("res://figur/figur.tscn")
## Fehlen neue Bilder, geht es höchstens so viele Takte geradeaus weiter.
const WEITER: float = 6.0
const HOERWEITE: float = 45.0

var nr: int = 0
var figur: Figur
## Was gerade gezeichnet wird. null, solange noch nichts da ist.
var lage: Lage

var _verlauf: Lagenverlauf = Lagenverlauf.new()
var _schuesse: Array[Dictionary] = []
var _lade_k: float = Lage.NICHT


func _ready() -> void:
	figur = FIGUR.instantiate()
	figur.hide()
	add_child(figur)


func merke(takt: int, neu: Lage) -> void:
	_verlauf.merke(takt, neu)


func letzter_takt() -> int:
	return _verlauf.letzter_takt()


## schuss: takt, platz, ort und am_koerper. Zu sehen ist er erst, wenn die Figur so weit ist.
func merke_schuss(schuss: Dictionary) -> void:
	_schuesse.append(schuss)


func zeige(takt: float, dt: float) -> void:
	var neu: Lage = _verlauf.bei(takt)
	if neu == null:
		return
	var zu_weit: float = takt - _verlauf.letzter_takt()
	if zu_weit > 0.0 and neu.hat(Lage.Merkmal.LEBT):
		neu = Lage.zwischen(neu, neu, 1.0)
		neu.ort += Vector3(neu.tempo.x, 0.0, neu.tempo.z) * minf(zu_weit, WEITER) / Engine.physics_ticks_per_second
	var alt: Lage = lage
	lage = neu
	var phase: float = figur.schrittphase
	figur.show()
	figur.bild(dt, lage)
	if alt != null:
		_spiele_geraeusche(alt, phase)
	while not _schuesse.is_empty() and _schuesse[0].takt <= takt:
		var schuss: Dictionary = _schuesse.pop_front()
		figur.schiesse()
		hat_geschossen.emit(self, schuss)


func _spiele_geraeusche(alt: Lage, phase: float) -> void:
	var kamera: Camera3D = get_viewport().get_camera_3d()
	if not lage.hat(Lage.Merkmal.LEBT) or kamera == null or kamera.global_position.distance_to(lage.ort) > HOERWEITE:
		_lade_k = lage.laden
		return
	var tempo: float = Vector2(lage.tempo.x, lage.tempo.z).length()
	# Ein Fuß setzt auf, wenn die Schrittlage 0 oder PI überschreitet
	if tempo > 0.8 and lage.hat(Lage.Merkmal.AM_BODEN) and floori(phase / PI) != floori(figur.schrittphase / PI):
		var staerke: float = clampf(tempo / 7.7, 0.15, 1.0) * (1.0 if lage.hoehe > 1.5 else 0.45)
		Klang.spiele_am_ort(&"schritt", lage.ort, self, linear_to_db(staerke) - 2.0)
	if lage.hat(Lage.Merkmal.AM_BODEN) and not alt.hat(Lage.Merkmal.AM_BODEN) and alt.tempo.y < -2.0:
		Klang.spiele_am_ort(&"landung", lage.ort, self, -4.0)
	if lage.laden >= 0.0:
		var plan: Ladeplan = Ladeplan.new(lage.platz == 0, lage.hat(Lage.Merkmal.PATRONEN))
		var liste: Dictionary[float, StringName] = plan.klaenge()
		for punkt: float in liste:
			if punkt > _lade_k and punkt <= lage.laden:
				Klang.spiele_am_ort(liste[punkt], lage.ort + Vector3.UP * 1.2, self, -6.0)
	_lade_k = lage.laden
