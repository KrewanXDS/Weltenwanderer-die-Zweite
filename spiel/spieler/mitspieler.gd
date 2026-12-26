class_name Mitspieler
extends Node3D
## Ein anderer Teilnehmer beim Spieler: sammelt seine Lagen vom Server, zeigt sie 100 ms später weich
## und spielt seine Schüsse und Geräusche.

signal hat_geschossen(wer: Mitspieler, schuss: Dictionary)
## laut = 0 bis 1 am Ohr, für die Geräusch-Anzeige
signal zu_hoeren(wer: Mitspieler, art: Geraeuschanzeige.Art, laut: float)

const FIGUR: PackedScene = preload("res://figur/figur.tscn")
## Fehlen neue Bilder, geht es höchstens so viele Takte geradeaus weiter.
const WEITER: float = 6.0
const HOERWEITE: float = 45.0
## So viel kräftiger zeigt die Geräusch-Anzeige Schritte, wie im alten Spiel.
const SCHRITT_LAUT: float = 1.6
const FREUND: Color = Color("6fb6ff")
const GEGNER: Color = Color("ff8470")

var nr: int = 0
var figur: Figur
## Was gerade gezeichnet wird. null, solange noch nichts da ist.
var lage: Lage
## Man sieht gerade durch seine Augen. Dann stört die eigene Figur nur.
var aus_den_augen: bool = false

var _verlauf: Lagenverlauf = Lagenverlauf.new()
var _schuesse: Array[Dictionary] = []
## Klänge, die erst nach dem Schuss kommen: Zeitpunkt des Durchladens
var _durchladen_in: float = 0.0
var _lade_k: float = Lage.NICHT
var _schild: Label3D


func _ready() -> void:
	figur = FIGUR.instantiate()
	figur.hide()
	add_child(figur)


## Im Team: farbige Binden an den Armen, bei Freunden dazu der Name über dem Kopf.
func kennzeichne(name_neu: String, in_teams: bool, freund: bool) -> void:
	figur.trage_binde((FREUND if freund else GEGNER) if in_teams else Color.TRANSPARENT)
	if not freund:
		if _schild != null:
			_schild.queue_free()
			_schild = null
		return
	if _schild == null:
		_schild = Label3D.new()
		_schild.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_schild.no_depth_test = true
		_schild.fixed_size = true
		_schild.pixel_size = 0.0011
		_schild.font_size = 26
		_schild.outline_size = 8
		_schild.outline_modulate = Color(0.0, 0.0, 0.0, 0.6)
		_schild.modulate = FREUND
		_schild.hide()
		add_child(_schild)
	_schild.text = name_neu


func merke(takt: int, neu: Lage) -> void:
	_verlauf.merke(takt, neu)


func letzter_takt() -> int:
	return _verlauf.letzter_takt()


## schuss: takt, waffe, orte und am_koerper. Zu sehen ist er erst, wenn die Figur so weit ist.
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
	figur.visible = not aus_den_augen
	figur.bild(dt, lage)
	if _schild != null:
		_schild.visible = lage.hat(Lage.Merkmal.LEBT) and not aus_den_augen
		_schild.global_position = lage.ort + Vector3.UP * (lage.hoehe + 0.35)
	if alt != null:
		_spiele_geraeusche(alt, phase)
	if _durchladen_in > 0.0:
		_durchladen_in -= dt
		if _durchladen_in <= 0.0 and lage.hat(Lage.Merkmal.LEBT):
			Klang.spiele_am_ort(figur.bauart().verschluss_klang, lage.ort + Vector3.UP * 1.2, self, linear_to_db(0.9), Klang.WEITE_LADEN)
			_melde_laden(get_viewport().get_camera_3d().global_position.distance_to(lage.ort) if get_viewport().get_camera_3d() != null else INF)
	while not _schuesse.is_empty() and _schuesse[0].takt <= takt:
		var schuss: Dictionary = _schuesse.pop_front()
		if not schuss.has("hieb"):
			figur.schiesse()
			_durchladen_in = figur.bauart().verschluss_nach
		elif schuss.hieb <= Messerbahn.STICH:
			figur.schlage(schuss.hieb)
		hat_geschossen.emit(self, schuss)


func _spiele_geraeusche(alt: Lage, phase: float) -> void:
	var kamera: Camera3D = get_viewport().get_camera_3d()
	var weit: float = kamera.global_position.distance_to(lage.ort) if kamera != null else INF
	if not lage.hat(Lage.Merkmal.LEBT) or weit > HOERWEITE:
		_lade_k = lage.laden
		return
	var tempo: float = Vector2(lage.tempo.x, lage.tempo.z).length()
	# Ein Fuß setzt auf, wenn die Schrittlage 0 oder PI überschreitet
	if tempo > 0.8 and lage.hat(Lage.Merkmal.AM_BODEN) and floori(phase / PI) != floori(figur.schrittphase / PI):
		var staerke: float = clampf(tempo / 7.7, 0.15, 1.0) * (1.0 if lage.hoehe > 1.5 else 0.45)
		Klang.spiele_am_ort(&"schritt_fremd", lage.ort, self, linear_to_db(staerke), Klang.WEITE_SCHRITT * staerke)
		zu_hoeren.emit(self, Geraeuschanzeige.Art.SCHRITT, SCHRITT_LAUT * staerke * Klang.abfall(weit, Klang.WEITE_SCHRITT * staerke))
	if lage.laden >= 0.0:
		var plan: Ladeplan = Ladeplan.fuer(Waffenregel.WAFFEN[lage.waffe], lage.hat(Lage.Merkmal.PATRONEN))
		var liste: Dictionary[float, StringName] = plan.klaenge()
		for punkt: float in liste:
			if punkt > _lade_k and punkt <= lage.laden:
				Klang.spiele_am_ort(liste[punkt], lage.ort + Vector3.UP * 1.2, self, linear_to_db(0.9), Klang.WEITE_LADEN)
				_melde_laden(weit)
	_lade_k = lage.laden


func _melde_laden(weit: float) -> void:
	zu_hoeren.emit(self, Geraeuschanzeige.Art.NACHLADEN, 0.9 * Klang.abfall(weit, Klang.WEITE_LADEN))
