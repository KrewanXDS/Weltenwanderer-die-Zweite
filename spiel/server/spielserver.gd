class_name Spielserver
extends Node
## Führt die Runde auf dem Server: nimmt Eingaben an, rechnet Bewegung und Schüsse, meldet das Ergebnis.
## Start: Weltenwanderer.exe --headless -- --server [--port=27420] [--karte=testhalle] [--spielart=duell] [--sofort]
##
## Ablauf: Alle stehen im LAGER, der Anführer wählt und startet. Nach der RUNDE zeigt ENDE kurz die Tabelle,
## dann stehen alle wieder im Lager.

enum Phase { LAGER, RUNDE, ENDE }

const ARG_SERVER: String = "--server"
const ARG_PORT: String = "--port"
const ARG_KARTE: String = "--karte"
const ARG_SPIELART: String = "--spielart"
## Ohne Lager: Die Runde läuft vom Start an, wer kommt, spielt gleich mit.
const ARG_SOFORT: String = "--sofort"
## Kürzere oder längere Runden: Ziel und Dauer in Sekunden, statt der Werte der Spielart
const ARG_ABSCHUESSE: String = "--abschuesse"
const ARG_DAUER: String = "--dauer"
## Nur vom eigenen Rechner erreichbar und Ende, sobald der eine Spieler geht
const ARG_ALLEIN: String = "--allein"
## Wer sich mit diesem Schlüssel anmeldet, ist der Gastgeber. Geht er, endet der Server.
const ARG_SCHLUESSEL: String = "--schluessel"
## Läuft weiter, auch wenn niemand da ist. Für einen festen Server.
const ARG_DAUERHAFT: String = "--dauerhaft"
const WARTEZEIT: float = 30.0
const STAND_ALLE_TAKTE: int = 2
const LEUTE_ALLE_TAKTE: int = 60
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
const TABELLE: int = 600

var _teilnehmer: Dictionary[int, Teilnehmer] = {}
var _karte: Karte
var _kartenname: String
var _startwahl: Startwahl = Startwahl.new()
var _spielart: Spielart
var _phase: Phase = Phase.LAGER
var _phase_seit: int = 0
var _sieger: int = 0
var _allein: bool = false
var _sofort: bool = false
var _dauerhaft: bool = false
var _schluessel: String = ""
var _leer_seit: float = 0.0
var _takt: int = 0
var _endet: bool = false


func _ready() -> void:
	Engine.max_fps = 120
	_allein = Startargumente.hat(ARG_ALLEIN)
	_sofort = Startargumente.hat(ARG_SOFORT)
	_dauerhaft = Startargumente.hat(ARG_DAUERHAFT)
	_schluessel = Startargumente.wert(ARG_SCHLUESSEL)
	var port: int = Netz.PORT
	if Startargumente.wert(ARG_PORT).is_valid_int():
		port = Startargumente.wert(ARG_PORT).to_int()
	_kartenname = Startargumente.wert(ARG_KARTE)
	if _kartenname.is_empty():
		_kartenname = Karte.STANDARD
	_spielart = Spielart.finde(Startargumente.wert(ARG_SPIELART))
	if _spielart == null:
		_spielart = Spielart.finde(Spielart.FREI if _allein or _sofort else Spielart.DUELL)
	_setze_spielart(_spielart)
	# Auch ohne Sofortstart laden: Eine falsche Karte soll beim Start auffallen, nicht erst in der Runde
	if not _lade_karte():
		get_tree().quit(1)
		return
	if _allein or _sofort:
		_phase = Phase.RUNDE
	Netz.spieler_angemeldet.connect(_nimm_auf)
	Netz.spieler_bereit.connect(_lass_hinein)
	Netz.spieler_gegangen.connect(_entferne)
	Netz.eingaben_erhalten.connect(_merke_eingaben)
	Netz.bereit_gemeldet.connect(_merke_bereit)
	Netz.waffe_gewaehlt.connect(_merke_waffe)
	Netz.runde_verlassen.connect(_lass_hinaus)
	Netz.raum_gewaehlt.connect(_waehle_raum)
	Netz.runde_gestartet.connect(func(kennung: int) -> void:
		if _ist_anfuehrer(kennung) and _phase == Phase.LAGER:
			_beginne_runde())
	Netz.runde_beendet.connect(func(kennung: int) -> void:
		if _ist_anfuehrer(kennung) and _phase != Phase.LAGER:
			_kehre_ins_lager_zurueck())
	var fehler: Error = Netz.starte_server(port, _allein, 1 if _allein else HOECHSTENS_SPIELER)
	if fehler != OK:
		printerr("Der Server kann Port %d nicht öffnen: %s" % [port, error_string(fehler)])
		get_tree().quit(1)
		return
	print("Server bereit auf Port %d, Karte %s" % [port, _kartenname])


func _physics_process(dt: float) -> void:
	_takt += 1
	if _phase == Phase.RUNDE and _spielart.dauer > 0 and _takt - _phase_seit >= _spielart.dauer * Engine.physics_ticks_per_second:
		_beende_runde()
	elif _phase == Phase.ENDE and _takt - _phase_seit >= TABELLE:
		_kehre_ins_lager_zurueck()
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
	if _phase != Phase.RUNDE:
		# Während der Tabelle passiert niemandem mehr etwas
		schuss.erase("opfer")
		return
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
	if _spielart.abschuesse > 0 and taeter.abschuesse >= _spielart.abschuesse:
		_beende_runde()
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
	t.spieler.waffen.platz = t.waffe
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
		liste.append(t.zeile())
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
	t.waehle_waffe(angaben.get("waffe"))
	t.gastgeber = _allein or (not _schluessel.is_empty() and angaben.get("schluessel") is String and angaben.schluessel == _schluessel)
	_teilnehmer[kennung] = t
	Netz.sende_angenommen(kennung, t.nr, _raum())
	_sende_raum()
	_sende_leute()


func _lass_hinein(kennung: int) -> void:
	var t: Teilnehmer = _teilnehmer.get(kennung)
	if t == null or t.ist_drin() or _endet or _phase == Phase.LAGER:
		return
	t.spieler = SPIELER.instantiate()
	add_child(t.spieler)
	var ziele: PackedByteArray = []
	for ziel: Ziel in _karte.ziele:
		ziele.append(1 if ziel.steht else 0)
	Netz.sende_willkommen(kennung, t.startwert, ziele)
	_steige_ein(t)
	_sende_leute()


func _entferne(kennung: int) -> void:
	var t: Teilnehmer = _teilnehmer.get(kennung)
	if t == null:
		return
	_teilnehmer.erase(kennung)
	var war_drin: bool = t.ist_drin()
	t.verlasse_runde()
	if t.gastgeber:
		_schliesse()
		return
	_sende_leute()
	_sende_raum()
	if war_drin or _teilnehmer.is_empty():
		_pruefe_ob_leer()


## Einer geht ins Lager zurück, die anderen spielen weiter.
func _lass_hinaus(kennung: int) -> void:
	var t: Teilnehmer = _teilnehmer.get(kennung)
	if t == null or not t.ist_drin():
		return
	t.verlasse_runde()
	_sende_leute()
	_pruefe_ob_leer()


func _pruefe_ob_leer() -> void:
	if _phase != Phase.LAGER and _drinnen().is_empty() and not _sofort and not _allein:
		_kehre_ins_lager_zurueck()


# ---------- Lager und Runde ----------
func _merke_bereit(kennung: int, an: bool) -> void:
	if _phase == Phase.LAGER:
		_teilnehmer[kennung].bereit = an
		_sende_leute()


func _merke_waffe(kennung: int, platz: int) -> void:
	_teilnehmer[kennung].waehle_waffe(platz)
	_sende_leute()


func _waehle_raum(kennung: int, karte: String, spielart: String) -> void:
	var eintrag: Kartenliste.Eintrag = Kartenliste.finde(karte)
	if not _ist_anfuehrer(kennung) or _phase != Phase.LAGER or eintrag == null or not eintrag.spielarten.has(StringName(spielart)):
		return
	_kartenname = karte
	_setze_spielart(Spielart.finde(spielart))
	_sende_raum()


func _setze_spielart(neu: Spielart) -> void:
	_spielart = neu.duplicate()
	if Startargumente.wert(ARG_ABSCHUESSE).is_valid_int():
		_spielart.abschuesse = Startargumente.wert(ARG_ABSCHUESSE).to_int()
	if Startargumente.wert(ARG_DAUER).is_valid_int():
		_spielart.dauer = Startargumente.wert(ARG_DAUER).to_int()


## Der Gastgeber führt an. Auf einem festen Server ohne Gastgeber ist es, wer am längsten da ist.
func _anfuehrer() -> Teilnehmer:
	for t: Teilnehmer in _teilnehmer.values():
		if t.gastgeber:
			return t
	return _teilnehmer.values()[0] if not _teilnehmer.is_empty() else null


func _ist_anfuehrer(kennung: int) -> bool:
	var t: Teilnehmer = _anfuehrer()
	return t != null and t.kennung == kennung


func _lade_karte() -> bool:
	if _karte != null:
		_karte.free()
	_karte = Karte.lade(_kartenname)
	if _karte == null:
		return false
	add_child(_karte)
	for ziel: Ziel in _karte.ziele:
		ziel.stand_geaendert.connect(_melde_ziel.bind(ziel))
	return true


func _beginne_runde() -> void:
	if not _lade_karte():
		return
	_startwahl = Startwahl.new()
	_sieger = 0
	for t: Teilnehmer in _teilnehmer.values():
		t.abschuesse = 0
		t.tode = 0
		t.bereit = false
	_sende_leute()
	_setze_phase(Phase.RUNDE)


func _beende_runde() -> void:
	_sieger = Spielart.sieger(_drinnen().map(func(t: Teilnehmer) -> Array: return t.zeile()))
	_sende_leute()
	_setze_phase(Phase.ENDE)


func _kehre_ins_lager_zurueck() -> void:
	for t: Teilnehmer in _teilnehmer.values():
		t.verlasse_runde()
	_sende_leute()
	_setze_phase(Phase.LAGER)


## Der Gastgeber ist weg: allen Bescheid geben, kurz warten, bis es angekommen ist, dann enden.
func _schliesse() -> void:
	_endet = true
	if not _teilnehmer.is_empty():
		for kennung: int in _teilnehmer:
			Netz.sende_ende(kennung, "Der Gastgeber hat das Lager verlassen.")
		await get_tree().create_timer(0.4).timeout
	get_tree().quit()


func _raum() -> Dictionary:
	var rest: float = -1.0
	if _phase == Phase.RUNDE and _spielart.dauer > 0:
		rest = _spielart.dauer - (_takt - _phase_seit) / float(Engine.physics_ticks_per_second)
	elif _phase == Phase.ENDE:
		rest = (TABELLE - (_takt - _phase_seit)) / float(Engine.physics_ticks_per_second)
	var anfuehrer: Teilnehmer = _anfuehrer()
	return {
		"karte": _kartenname, "spielart": String(_spielart.kennung), "phase": _phase, "rest": rest,
		"anfuehrer": anfuehrer.nr if anfuehrer != null else 0, "sieger": _sieger,
	}


func _setze_phase(neu: Phase) -> void:
	if neu == _phase:
		return
	_phase = neu
	_phase_seit = _takt
	_sende_raum()


func _sende_raum() -> void:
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
