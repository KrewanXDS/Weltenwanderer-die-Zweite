class_name Runde
extends Node3D
## Eine laufende Runde beim Spieler. Startet dafür im Hintergrund einen eigenen Server, der nur von
## diesem Rechner erreichbar ist, oder verbindet sich mit --verbinde=<Adresse>[:Port].

const ARG_VERBINDE: String = "--verbinde"
const SPIELER: PackedScene = preload("res://spieler/spieler.tscn")
const WARTEN: float = 20.0
const VERSUCH: float = 2.0
const HUELSENLAENGE: Array[float] = [0.045, 0.019]

var laeuft: bool = false
var karte: Karte
var spieler: Spieler

var server_pid: int = -1
var _wartet: float = 0.0
var _versuch: float = 0.0
var _adresse: String = Netz.NUR_HIER
var _port: int = 0
var _beendet: bool = false

@onready var steuerung: Steuerung = $Steuerung
@onready var wirkung: Wirkung = $Wirkung
@onready var anzeige: Anzeige = $Anzeige
@onready var _pause: Pause = $Pause


func _ready() -> void:
	Einstellungen.lade()
	Einstellungen.wende_an()
	anzeige.melde("Lade Karte …")
	Netz.willkommen.connect(_beginne)
	Netz.getrennt.connect(_zeige_ende)
	Netz.schuss_erhalten.connect(anzeige.zeige_schuss)
	Netz.ziel_erhalten.connect(_stelle_ziel)
	steuerung.geschossen.connect(_zeige_schuss)
	steuerung.schritt_getan.connect(func(staerke: float) -> void: Klang.spiele(&"schritt", self, linear_to_db(staerke) - 6.0, 0.08))
	steuerung.gelandet.connect(func(tempo: float) -> void: Klang.spiele(&"landung", self, linear_to_db(clampf(tempo / 7.0, 0.2, 1.0)) - 5.0))
	steuerung.ansicht.klang.connect(_spiele_waffenklang)
	_pause.geschlossen.connect(func() -> void: steuerung.bedienbar = true)
	karte = Karte.lade(Startargumente.wert(Spielserver.ARG_KARTE))
	if karte == null:
		_zeige_ende("Diese Karte gibt es nicht.")
		return
	add_child(karte)
	_suche_server()


func _suche_server() -> void:
	var ziel: String = Startargumente.wert(ARG_VERBINDE)
	if ziel.is_empty():
		_port = freier_port()
		server_pid = starte_server(_port, Startargumente.wert(Spielserver.ARG_KARTE))
		if server_pid < 0:
			_zeige_ende("Der Server im Hintergrund lässt sich nicht starten.")
			return
	else:
		var teile: PackedStringArray = ziel.split(":")
		_adresse = teile[0]
		_port = teile[1].to_int() if teile.size() > 1 else Netz.PORT
	anzeige.melde("Verbinde …")
	Netz.verbinde(_adresse, _port)


static func freier_port() -> int:
	var probe: PacketPeerUDP = PacketPeerUDP.new()
	if probe.bind(0, Netz.NUR_HIER) != OK:
		return Netz.PORT
	var port: int = probe.get_local_port()
	probe.close()
	return port


## Startet dieselbe Exe noch einmal ohne Bild als Server. Ergebnis: Prozessnummer oder -1.
static func starte_server(port: int, id: String) -> int:
	var argumente: PackedStringArray = ["--headless"]
	if OS.has_feature("editor"):
		argumente.append_array(["--path", ProjectSettings.globalize_path("res://")])
	argumente.append_array(["--", "--server", Spielserver.ARG_ALLEIN, "%s=%d" % [Spielserver.ARG_PORT, port]])
	if not id.is_empty():
		argumente.append("%s=%s" % [Spielserver.ARG_KARTE, id])
	return OS.create_process(OS.get_executable_path(), argumente)


func _process(dt: float) -> void:
	if laeuft:
		anzeige.bild(dt, steuerung)
		return
	if _beendet or karte == null:
		return
	# Ein einzelnes langsames Bild beim Laden soll keinen laufenden Versuch abbrechen
	_wartet += minf(dt, 0.1)
	_versuch += minf(dt, 0.1)
	if _wartet > WARTEN:
		_zeige_ende("Der Server antwortet nicht. Bitte das Spiel neu starten.")
	elif _versuch > VERSUCH and not Netz.ist_verbunden():
		# Der Server braucht einen Moment, bis er zuhört
		_versuch = 0.0
		Netz.verbinde(_adresse, _port)


func _beginne(startwert: int, stand: Array, ziele: PackedByteArray) -> void:
	if laeuft:
		return
	spieler = SPIELER.instantiate()
	add_child(spieler)
	spieler.waffen.vorrat_endlos = karte.vorrat_endlos
	for i: int in mini(ziele.size(), karte.ziele.size()):
		karte.ziele[i].setze_stand(ziele[i] == 1)
	steuerung.beginne(spieler, stand, startwert, karte.startplatz(0).basis)
	laeuft = true
	anzeige.melde("")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(ereignis: InputEvent) -> void:
	if ereignis.is_action_pressed(&"ui_cancel"):
		if _beendet:
			get_tree().quit()
		elif laeuft and not _pause.visible:
			steuerung.bedienbar = false
			_pause.oeffne()
		elif _pause.visible:
			_pause.schliesse()
		get_viewport().set_input_as_handled()


func _notification(was: int) -> void:
	# Wer aus dem Fenster wechselt, soll nicht blind weiterschießen
	if was == NOTIFICATION_APPLICATION_FOCUS_OUT and laeuft and not _pause.visible:
		steuerung.bedienbar = false
		_pause.oeffne()


func _zeige_schuss(strahl: Dictionary) -> void:
	var ansicht: Waffenansicht = steuerung.ansicht
	var waffe: Waffendaten = spieler.waffen.waffe()
	ansicht.schiesse(steuerung.sicht.zielen)
	Klang.spiele(waffe.kennung, self, -3.0, 0.03)
	wirkung.zeige_schuss(strahl, ansicht.ort_in_der_welt(&"muendung"))
	var tempo: Vector3 = spieler.bewegung.zustand.tempo
	wirkung.wirf_huelse(ansicht.ort_in_der_welt(&"auswurf"), steuerung.kamera.global_basis, tempo, HUELSENLAENGE[spieler.waffen.platz])
	if spieler.waffen.magazine[spieler.waffen.platz] == 0:
		Klang.spiele(&"leer", self, -8.0)


func _spiele_waffenklang(name: StringName) -> void:
	Klang.spiele(name, self, -6.0)


func _stelle_ziel(kennung: int, steht: bool) -> void:
	if kennung < 0 or kennung >= karte.ziele.size():
		return
	var ziel: Ziel = karte.ziele[kennung]
	if ziel.steht != steht:
		Klang.spiele_am_ort(&"klapp_steht" if steht else &"klapp_faellt", ziel.global_position + Vector3.UP, self, -2.0)
	ziel.setze_stand(steht)


func _zeige_ende(grund: String) -> void:
	_beendet = true
	laeuft = false
	steuerung.bedienbar = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	anzeige.melde(grund + "\n\nEscape beendet das Spiel.")


func _exit_tree() -> void:
	Netz.trenne()
	# Der Server gehört nur zu dieser Runde. Liefe er weiter, wäre die Exe für ein Update gesperrt.
	if server_pid > 0 and OS.is_process_running(server_pid):
		OS.kill(server_pid)
