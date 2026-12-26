class_name Spielserver
extends Node
## Führt die Runde auf dem Server: nimmt Eingaben an, rechnet Bewegung und Schüsse, meldet das Ergebnis.
## Start: Weltenwanderer.exe --headless -- --server [--port=27420] [--karte=testhalle] [--allein]

## Bisher wird frei gegeneinander gespielt, eine Runde endet also nicht. ENDE brauchen erst die Spielarten.
enum Phase { WARTEN, RUNDE, ENDE }

const ARG_SERVER: String = "--server"
const ARG_PORT: String = "--port"
const ARG_KARTE: String = "--karte"
## Nur vom eigenen Rechner erreichbar und Ende, sobald der eine Spieler geht
const ARG_ALLEIN: String = "--allein"
## Wer sich mit diesem Schlüssel anmeldet, ist der Gastgeber. Geht er, endet der Server.
const ARG_SCHLUESSEL: String = "--schluessel"
## Läuft weiter, auch wenn niemand da ist. Für einen festen Server.
const ARG_DAUERHAFT: String = "--dauerhaft"
const WARTEZEIT: float = 30.0
const STAND_ALLE_TAKTE: int = 2
const LEUTE_ALLE_TAKTE: int = 60
const SPIELART: String = "frei"
const SPIELER: PackedScene = preload("res://spieler/spieler.tscn")
const HOECHSTENS_SPIELER: int = 16
## Weiter als 350 ms wird nicht zurückgerechnet, sonst trifft man Leute hinter der Deckung. Darin stecken
## 100 ms Zwischenbilder, die Laufzeit hin und zurück und der Eingabepuffer. Das reicht bis etwa 200 ms Ping.
const HOECHSTENS_ZURUECK: float = 21.0
## SPIELREGELN.md, Abschnitt 6, in Takten zu 1/60 s
const WIEDEREINSTIEG: int = 240
const SCHUTZ: int = 150
const HEILEN_NACH: int = 300
const HEILEN_JE_SEKUNDE: float = 20.0

var _teilnehmer: Dictionary[int, Teilnehmer] = {}
var _karte: Karte
var _kartenname: String
var _startwahl: Startwahl = Startwahl.new()
var _phase: Phase = Phase.WARTEN
var _allein: bool = false
var _dauerhaft: bool = false
var _schluessel: String = ""
var _leer_seit: float = 0.0
var _takt: int = 0
var _endet: bool = false


func _ready() -> void:
	Engine.max_fps = 120
	_allein = Startargumente.hat(ARG_ALLEIN)
	_dauerhaft = Startargumente.hat(ARG_DAUERHAFT)
	_schluessel = Startargumente.wert(ARG_SCHLUESSEL)
	var port: int = Netz.PORT
	if Startargumente.wert(ARG_PORT).is_valid_int():
		port = Startargumente.wert(ARG_PORT).to_int()
	_kartenname = Startargumente.wert(ARG_KARTE)
	if _kartenname.is_empty():
		_kartenname = Karte.STANDARD
	_karte = Karte.lade(_kartenname)
	if _karte == null:
		get_tree().quit(1)
		return
	add_child(_karte)
	for ziel: Ziel in _karte.ziele:
		ziel.stand_geaendert.connect(_melde_ziel.bind(ziel))
	Netz.spieler_angemeldet.connect(_nimm_auf)
	Netz.spieler_bereit.connect(_lass_hinein)
	Netz.spieler_gegangen.connect(_entferne)
	Netz.eingaben_erhalten.connect(_merke_eingaben)
	var fehler: Error = Netz.starte_server(port, _allein, 1 if _allein else HOECHSTENS_SPIELER)
	if fehler != OK:
		printerr("Der Server kann Port %d nicht öffnen: %s" % [port, error_string(fehler)])
		get_tree().quit(1)
		return
	print("Server bereit auf Port %d, Karte %s" % [port, _kartenname])


func _physics_process(dt: float) -> void:
	_takt += 1
	var alle: Array[Teilnehmer] = _drinnen()
	for t: Teilnehmer in alle:
		if t.lebt():
			_rechne(t, dt)
		else:
			t.verwirf_eingaben()
			if _takt >= t.wieder_ab:
				_steige_ein(t)
	for t: Teilnehmer in alle:
		if t.lebt() and _takt >= t.heilt_ab:
			t.leben = minf(Teilnehmer.LEBEN, t.leben + HEILEN_JE_SEKUNDE * dt)
		t.verlauf.merke(_takt, Lage.von(t.spieler, t.nr, t.lebt(), _takt < t.schutz_bis))
	if _takt % STAND_ALLE_TAKTE == 0:
		_sende_staende(alle)
	if _takt % LEUTE_ALLE_TAKTE == 0:
		_sende_leute()
	_leer_seit = _leer_seit + dt if _teilnehmer.is_empty() else 0.0
	if _leer_seit > WARTEZEIT and not _dauerhaft:
		get_tree().quit()


func _drinnen() -> Array[Teilnehmer]:
	return _teilnehmer.values().filter(func(t: Teilnehmer) -> bool: return t.ist_drin())


func _rechne(t: Teilnehmer, dt: float) -> void:
	for e: Eingabe in t.naechste():
		if t.spieler.rechne(e, dt):
			_schiesse(t, e.gesehen)


## Stellt die anderen dorthin zurück, wo der Schütze sie gesehen hat, und rechnet dann den Treffer.
func _schiesse(t: Teilnehmer, gesehen: float) -> void:
	t.schutz_bis = 0
	var damals: float = clampf(gesehen, _takt - HOECHSTENS_ZURUECK, _takt)
	var gegner: Array[Lage] = []
	for a: Teilnehmer in _drinnen():
		if a != t and a.lebt():
			var lage: Lage = a.verlauf.bei(damals)
			if lage != null and lage.hat(Lage.Merkmal.LEBT):
				gegner.append(lage)
	var schuss: Dictionary = Trefferrechnung.schiesse(t.spieler, t.startwert, gegner)
	var opfer: Teilnehmer = _mit_nr(schuss.get("opfer", 0))
	if opfer != null:
		_verletze(opfer, t, schuss)
	Netz.sende_schuss(t.kennung, schuss)
	for a: Teilnehmer in _drinnen():
		if a != t:
			Netz.sende_fremdschuss(a.kennung, t.nr, _takt, schuss.waffe, schuss.ort, opfer != null)


## Zieht den Schaden ab und ergänzt den Schuss um umgefallen, falls das Opfer ausscheidet.
func _verletze(opfer: Teilnehmer, taeter: Teilnehmer, schuss: Dictionary) -> void:
	if _takt < opfer.schutz_bis:
		schuss.schaden = 0
		schuss.geschuetzt = true
		return
	opfer.leben = maxf(0.0, opfer.leben - schuss.schaden)
	opfer.heilt_ab = _takt + HEILEN_NACH
	Netz.sende_schaden(opfer.kennung, ceili(opfer.leben), schuss.schaden, taeter.spieler.auge())
	if opfer.lebt():
		return
	schuss.umgefallen = true
	taeter.abschuesse += 1
	opfer.tode += 1
	opfer.wieder_ab = _takt + WIEDEREINSTIEG
	for a: Teilnehmer in _drinnen():
		Netz.sende_ausgeschaltet(a.kennung, taeter.nr, opfer.nr, schuss.kopf, schuss.waffe)
	_sende_leute()


func _steige_ein(t: Teilnehmer) -> void:
	var gegner: Array[Vector3] = []
	for a: Teilnehmer in _drinnen():
		if a != t and a.lebt():
			gegner.append(a.spieler.auge())
	# Die Schussnummer läuft weiter, sonst wiederholt sich die Streuung in jedem Leben
	var nummer: int = t.spieler.waffen.schussnummer
	t.spieler.waffen = Waffenregel.new()
	t.spieler.waffen.schussnummer = nummer
	t.spieler.waffen.vorrat_endlos = _karte.vorrat_endlos
	t.spieler.setze_an(_startwahl.waehle(_karte, gegner, _takt))
	t.leben = Teilnehmer.LEBEN
	t.schutz_bis = _takt + SCHUTZ
	t.einstieg += 1
	t.verlauf.leere()
	Netz.sende_einstieg(t.kennung, t.einstieg, t.spieler.packe(), t.spieler.gier)


func _sende_staende(alle: Array[Teilnehmer]) -> void:
	for t: Teilnehmer in alle:
		var andere: Array[Lage] = []
		for a: Teilnehmer in alle:
			if a != t:
				andere.append(a.verlauf.bei(_takt))
		var stand: Array = t.spieler.packe() if t.lebt() else []
		Netz.sende_stand(t.kennung, _takt, t.letzte_nummer, t.einstieg, ceili(t.leben), stand, Lage.packe_alle(andere))


func _sende_leute() -> void:
	var liste: Array = []
	for t: Teilnehmer in _teilnehmer.values():
		liste.append([t.nr, t.name, t.abschuesse, t.tode, Netz.laufzeit(t.kennung)])
	for kennung: int in _teilnehmer:
		Netz.sende_leute(kennung, liste)


func _merke_eingaben(kennung: int, eingaben: Array[Eingabe]) -> void:
	var t: Teilnehmer = _teilnehmer.get(kennung)
	if t != null and t.ist_drin():
		t.merke(eingaben)


# ---------- Kommen und Gehen ----------
func _nimm_auf(kennung: int, angaben: Dictionary) -> void:
	if _endet:
		return
	var t: Teilnehmer = Teilnehmer.new()
	t.kennung = kennung
	t.nr = 1
	while _mit_nr(t.nr) != null:
		t.nr += 1
	t.name = _freier_name(Teilnehmer.saeubere_namen(angaben.get("name")))
	t.gastgeber = _allein or (not _schluessel.is_empty() and angaben.get("schluessel") is String and angaben.schluessel == _schluessel)
	_teilnehmer[kennung] = t
	Netz.sende_angenommen(kennung, t.nr, _raum())
	_sende_leute()


func _lass_hinein(kennung: int) -> void:
	var t: Teilnehmer = _teilnehmer.get(kennung)
	if t == null or t.ist_drin() or _endet:
		return
	t.spieler = SPIELER.instantiate()
	add_child(t.spieler)
	var ziele: PackedByteArray = []
	for ziel: Ziel in _karte.ziele:
		ziele.append(1 if ziel.steht else 0)
	Netz.sende_willkommen(kennung, t.startwert, ziele)
	_steige_ein(t)
	_setze_phase(Phase.RUNDE)


func _entferne(kennung: int) -> void:
	var t: Teilnehmer = _teilnehmer.get(kennung)
	if t == null:
		return
	_teilnehmer.erase(kennung)
	if t.ist_drin():
		t.spieler.queue_free()
	if t.gastgeber:
		_schliesse()
		return
	_sende_leute()
	if _drinnen().is_empty():
		_setze_phase(Phase.WARTEN)


## Der Gastgeber ist weg: allen Bescheid geben, kurz warten, bis es angekommen ist, dann enden.
func _schliesse() -> void:
	_endet = true
	if not _teilnehmer.is_empty():
		for kennung: int in _teilnehmer:
			Netz.sende_ende(kennung, "Der Gastgeber hat die Runde beendet.")
		await get_tree().create_timer(0.4).timeout
	get_tree().quit()


func _raum() -> Dictionary:
	return {"karte": _kartenname, "spielart": SPIELART, "phase": _phase}


func _setze_phase(neu: Phase) -> void:
	if neu == _phase:
		return
	_phase = neu
	for kennung: int in _teilnehmer:
		Netz.sende_raum(kennung, _raum())


func _mit_nr(nr: int) -> Teilnehmer:
	for t: Teilnehmer in _teilnehmer.values():
		if t.nr == nr:
			return t
	return null


func _freier_name(wunsch: String) -> String:
	var namen: Array = _teilnehmer.values().map(func(t: Teilnehmer) -> String: return t.name)
	var name_neu: String = wunsch
	var i: int = 2
	while namen.has(name_neu):
		name_neu = "%s %d" % [wunsch.left(Teilnehmer.NAME_LAENGE - 3), i]
		i += 1
	return name_neu


func _melde_ziel(ziel: Ziel) -> void:
	for t: Teilnehmer in _drinnen():
		Netz.sende_ziel(t.kennung, ziel.kennung, ziel.steht)
