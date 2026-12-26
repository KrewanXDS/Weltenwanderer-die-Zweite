class_name Spielserver
extends Node
## Führt die Runde auf dem Server: nimmt Eingaben an, rechnet Bewegung und Schüsse, meldet das Ergebnis.
## Start: Weltenwanderer.exe --headless -- --server [--port=27420] [--karte=testhalle] [--allein]

const ARG_PORT: String = "--port"
const ARG_KARTE: String = "--karte"
## Nur vom eigenen Rechner erreichbar und Ende, sobald der eine Spieler geht
const ARG_ALLEIN: String = "--allein"
const WARTEZEIT: float = 30.0
const STAND_ALLE_TAKTE: int = 2
const SPIELER: PackedScene = preload("res://spieler/spieler.tscn")
## So viele Takte darf ein Spieler nach einer Stockung höchstens nachholen.
const HOECHSTENS_NACHHOLEN: int = 12
const HOECHSTENS_JE_TAKT: int = 3


class Teilnehmer:
	var spieler: Spieler
	var startwert: int
	var wartend: Array[Eingabe] = []
	var letzte_nummer: int = 0
	## Ein Takt Zeit ergibt eine erlaubte Eingabe. So läuft niemand schneller, der mehr schickt.
	var guthaben: float = 2.0


var _teilnehmer: Dictionary[int, Teilnehmer] = {}
var _karte: Karte
var _allein: bool = false
var _leer_seit: float = 0.0
var _takt: int = 0


func _ready() -> void:
	Engine.max_fps = 120
	_allein = Startargumente.hat(ARG_ALLEIN)
	var port: int = Netz.PORT
	if Startargumente.wert(ARG_PORT).is_valid_int():
		port = Startargumente.wert(ARG_PORT).to_int()
	_karte = Karte.lade(Startargumente.wert(ARG_KARTE))
	if _karte == null:
		get_tree().quit(1)
		return
	add_child(_karte)
	for ziel: Ziel in _karte.ziele:
		ziel.stand_geaendert.connect(_melde_ziel.bind(ziel))
	Netz.spieler_angemeldet.connect(_nimm_auf)
	Netz.spieler_gegangen.connect(_entferne)
	Netz.eingaben_erhalten.connect(_merke_eingaben)
	var fehler: Error = Netz.starte_server(port, _allein, 1 if _allein else 16)
	if fehler != OK:
		printerr("Der Server kann Port %d nicht öffnen: %s" % [port, error_string(fehler)])
		get_tree().quit(1)
		return
	print("Server bereit auf Port %d, Karte %s" % [port, _karte.name])


func _physics_process(dt: float) -> void:
	_takt += 1
	for kennung: int in _teilnehmer:
		_rechne(kennung, _teilnehmer[kennung], dt)
	_leer_seit = _leer_seit + dt if _teilnehmer.is_empty() else 0.0
	if _leer_seit > WARTEZEIT:
		get_tree().quit()


func _rechne(kennung: int, t: Teilnehmer, dt: float) -> void:
	t.guthaben = minf(t.guthaben + 1.0, HOECHSTENS_NACHHOLEN)
	var gerechnet: int = 0
	while not t.wartend.is_empty() and t.guthaben >= 1.0 and gerechnet < HOECHSTENS_JE_TAKT:
		var e: Eingabe = t.wartend.pop_front()
		t.guthaben -= 1.0
		gerechnet += 1
		t.letzte_nummer = e.nummer
		if t.spieler.rechne(e, dt):
			var schuss: Dictionary = Trefferrechnung.schiesse(t.spieler, t.startwert)
			Netz.sende_schuss(kennung, schuss)
	if _takt % STAND_ALLE_TAKTE == 0 and t.letzte_nummer > 0:
		Netz.sende_stand(kennung, t.letzte_nummer, t.spieler.packe())


func _merke_eingaben(kennung: int, eingaben: Array[Eingabe]) -> void:
	var t: Teilnehmer = _teilnehmer.get(kennung)
	if t == null:
		return
	for e: Eingabe in eingaben:
		var neueste: int = t.wartend.back().nummer if not t.wartend.is_empty() else t.letzte_nummer
		if e.nummer > neueste and t.wartend.size() < HOECHSTENS_NACHHOLEN * 2:
			t.wartend.append(e)


func _nimm_auf(kennung: int) -> void:
	var t: Teilnehmer = Teilnehmer.new()
	t.startwert = randi()
	t.spieler = SPIELER.instantiate()
	add_child(t.spieler)
	t.spieler.waffen.vorrat_endlos = _karte.vorrat_endlos
	t.spieler.setze_an(_karte.startplatz(_teilnehmer.size()))
	_teilnehmer[kennung] = t
	var ziele: PackedByteArray = []
	for ziel: Ziel in _karte.ziele:
		ziele.append(1 if ziel.steht else 0)
	Netz.sende_willkommen(kennung, t.startwert, t.spieler.packe(), ziele)


func _entferne(kennung: int) -> void:
	_teilnehmer[kennung].spieler.queue_free()
	_teilnehmer.erase(kennung)
	if _allein:
		get_tree().quit()


func _melde_ziel(ziel: Ziel) -> void:
	for kennung: int in _teilnehmer:
		Netz.sende_ziel(kennung, ziel.kennung, ziel.steht)
