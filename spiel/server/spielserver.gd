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
## So viele spielen mit, Bots füllen auf
const ARG_PLAETZE: String = "--plaetze"
## Nur vom eigenen Rechner erreichbar und Ende, sobald der eine Spieler geht
const ARG_ALLEIN: String = "--allein"
## Wer sich mit diesem Schlüssel anmeldet, ist der Gastgeber. Geht er, endet der Server.
const ARG_SCHLUESSEL: String = "--schluessel"
## Läuft weiter, auch wenn niemand da ist. Für einen festen Server.
const ARG_DAUERHAFT: String = "--dauerhaft"
const WARTEZEIT: float = 30.0
const STAND_ALLE_TAKTE: int = 2
const LEUTE_ALLE_TAKTE: int = 60
## So oft erfährt ein Ausgeschiedener, wie viel Leben die haben, denen er zusehen darf.
const BEOBACHTUNG_ALLE_TAKTE: int = 12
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
## So lange wartet die Runde höchstens auf Leute, die noch laden.
const LADEN_HOECHSTENS: int = 1200
## Während sich eine Tür dreht, lässt sie sich nicht bedienen.
const TUER_PAUSE: int = 26

## Menschen, nach der Kennung ihrer Verbindung
var _teilnehmer: Dictionary[int, Teilnehmer] = {}
var _bots: Array[Teilnehmer] = []
var _karte: Karte
var _kartenname: String
var _startwahl: Startwahl = Startwahl.new()
var _spielart: Spielart
var _phase: Phase = Phase.LAGER
var _phase_seit: int = 0
## Takt des Startsignals, -1 = es fehlen noch Leute
var _start: int = 0
## Je Team
var _punkte: Array[int] = [0, 0]
var _tuer_frei_ab: Dictionary[int, int] = {}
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
		_bereite_vor()
	Netz.spieler_angemeldet.connect(_nimm_auf)
	Netz.spieler_bereit.connect(_lass_hinein)
	Netz.spieler_gegangen.connect(_entferne)
	Netz.eingaben_erhalten.connect(_merke_eingaben)
	Netz.bereit_gemeldet.connect(_merke_bereit)
	Netz.waffen_gewaehlt.connect(_merke_waffen)
	Netz.team_gewaehlt.connect(_merke_team)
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
	if _phase == Phase.RUNDE and _start < 0:
		_warte_auf_alle()
	elif _phase == Phase.RUNDE and _spielart.dauer > 0 and _takt - _start >= _spielart.dauer * Engine.physics_ticks_per_second:
		_beende_runde()
	elif _phase == Phase.ENDE and _takt - _phase_seit >= _enddauer():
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
			var vorher: float = t.leben
			t.leben = minf(Teilnehmer.LEBEN, t.leben + HEILEN_JE_SEKUNDE * dt)
			t.werte.geheilt += t.leben - vorher
		t.verlauf.merke(_takt, Lage.von(t.spieler, t.nr, t.lebt(), _takt < t.schutz_bis))
	if _takt % STAND_ALLE_TAKTE == 0:
		_sende_staende(alle)
	if _takt % BEOBACHTUNG_ALLE_TAKTE == 0:
		_sende_beobachtungen()
	if _takt % LEUTE_ALLE_TAKTE == 0:
		_sende_leute()
	_leer_seit = _leer_seit + dt if _teilnehmer.is_empty() else 0.0
	if _leer_seit > WARTEZEIT and not _dauerhaft:
		get_tree().quit()


## Menschen und Bots
func _alle() -> Array[Teilnehmer]:
	var alle: Array[Teilnehmer] = _teilnehmer.values()
	alle.append_array(_bots)
	return alle


func _drinnen() -> Array[Teilnehmer]:
	return _alle().filter(func(t: Teilnehmer) -> bool: return t.ist_drin())


## Menschen in der Runde. Nur sie bekommen Nachrichten.
func _menschen_drinnen() -> Array[Teilnehmer]:
	return _teilnehmer.values().filter(func(t: Teilnehmer) -> bool: return t.ist_drin())


static func sind_gegner(a: Teilnehmer, b: Teilnehmer) -> bool:
	return a != b and (a.team == 0 or a.team != b.team)


func _lebende_gegner(t: Teilnehmer) -> Array[Teilnehmer]:
	return _drinnen().filter(func(a: Teilnehmer) -> bool: return a.lebt() and sind_gegner(a, t))


func _lebende_freunde(t: Teilnehmer) -> Array[Teilnehmer]:
	return _drinnen().filter(func(a: Teilnehmer) -> bool: return a != t and a.lebt() and not sind_gegner(a, t))


## Vor dem Startsignal stehen alle still.
func _laeuft() -> bool:
	return _phase != Phase.RUNDE or (_start >= 0 and _takt >= _start)


func _rechne(t: Teilnehmer, dt: float) -> void:
	var eingaben: Array[Eingabe] = []
	if t.bot == null:
		eingaben = t.naechste()
	elif _phase == Phase.RUNDE and _laeuft():
		eingaben = [t.bot.denke(_takt, dt, _lebende_gegner(t), _lebende_freunde(t))]
	else:
		eingaben = [_stillstand(t)]
	for e: Eingabe in eingaben:
		if not _laeuft():
			e.weg = Vector2.ZERO
			e.tasten = 0
		if e.hat(Eingabe.Taste.BENUTZEN):
			_bediene_tuer(t)
		if t.spieler.rechne(e, dt):
			_schiesse(t, e.gesehen)
		elif t.spieler.waffen.klinge != Waffenregel.Klinge.NICHTS:
			_schlage(t, e.gesehen)
	if _phase == Phase.RUNDE:
		t.werte.gehe(t.spieler.bewegung.zustand.ort)


static func _stillstand(t: Teilnehmer) -> Eingabe:
	var e: Eingabe = Eingabe.new()
	e.gier = t.spieler.gier
	return e


## Die nächste Tür geht auf oder zu. Zu nur, wenn niemand darin steht.
func _bediene_tuer(t: Teilnehmer) -> void:
	var tuer: Tuer = _karte.tuer_bei(t.spieler.bewegung.zustand.ort)
	if tuer == null or _takt < _tuer_frei_ab.get(tuer.kennung, 0):
		return
	if tuer.zustand != 0:
		for a: Teilnehmer in _drinnen():
			if a.lebt() and tuer.versperrt(a.spieler.bewegung.zustand.ort):
				return
	_tuer_frei_ab[tuer.kennung] = _takt + TUER_PAUSE
	tuer.bediene(t.spieler.bewegung.zustand.ort)
	for a: Teilnehmer in _menschen_drinnen():
		Netz.sende_tuer(a.kennung, tuer.kennung, tuer.zustand)


## Stellt die Gegner dorthin zurück, wo der Schütze sie gesehen hat, und rechnet dann den Treffer.
## Durch das eigene Team gehen Schüsse hindurch.
func _schiesse(t: Teilnehmer, gesehen: float) -> void:
	t.schutz_bis = 0
	var strahlen: Array[Dictionary] = Trefferrechnung.finde(t.spieler, t.startwert, _damalige_gegner(t, gesehen))
	var schuss: Dictionary = Trefferrechnung.werte_aus(t.spieler, strahlen)
	var treffer: Array = ([schuss] + schuss.get("weitere", [])).filter(func(s: Dictionary) -> bool: return s.has("opfer"))
	# Vor dem Schaden zählen: Der letzte Abschuss beendet die Runde und verschickt die Zahlen
	if _phase == Phase.RUNDE:
		var zaehlen: Array = treffer.filter(func(s: Dictionary) -> bool: return _takt >= _mit_nr(s.opfer).schutz_bis)
		t.werte.zaehle_schuss(schuss.waffe, not zaehlen.is_empty(), zaehlen.any(func(s: Dictionary) -> bool: return s.get("kopf", false)))
	for einer: Dictionary in treffer:
		_verletze(_mit_nr(einer.opfer), t, einer)
	if t.bot == null:
		Netz.sende_schuss(t.kennung, schuss)
	var orte: PackedVector3Array = []
	var am_koerper: int = 0
	for i: int in strahlen.size():
		orte.append(strahlen[i].ort)
		am_koerper |= int(strahlen[i].has("gegner")) << i
	for a: Teilnehmer in _menschen_drinnen():
		if a != t:
			Netz.sende_fremdschuss(a.kennung, t.nr, _takt, schuss.waffe, orte, am_koerper)
	for b: Teilnehmer in _bots:
		if b != t and b.lebt():
			b.bot.sinne.hoere_schuss(t, sind_gegner(b, t))


func _damalige_gegner(t: Teilnehmer, gesehen: float) -> Array[Lage]:
	var damals: float = clampf(gesehen, _takt - HOECHSTENS_ZURUECK, _takt)
	var gegner: Array[Lage] = []
	for a: Teilnehmer in _lebende_gegner(t):
		var lage: Lage = a.verlauf.bei(damals)
		if lage != null and lage.hat(Lage.Merkmal.LEBT):
			gegner.append(lage)
	return gegner


## Das Messer holt aus oder trifft. Bots hören es nicht.
func _schlage(t: Teilnehmer, gesehen: float) -> void:
	t.schutz_bis = 0
	var waffen: Waffenregel = t.spieler.waffen
	if waffen.klinge == Waffenregel.Klinge.HOLT_AUS:
		_melde_hieb(t, Messerbahn.von(waffen), t.spieler.auge())
		return
	var strahl: Dictionary = Nahkampf.finde(t.spieler, waffen.sticht, _damalige_gegner(t, gesehen))
	var hieb: Dictionary = Nahkampf.werte_aus(t.spieler, waffen.sticht, strahl)
	if hieb.has("opfer"):
		_verletze(_mit_nr(hieb.opfer), t, hieb)
	if not hieb.is_empty() and t.bot == null:
		Netz.sende_schuss(t.kennung, hieb)
	if strahl.has("normale"):
		_melde_hieb(t, Messerbahn.TREFFER if strahl.has("gegner") else Messerbahn.WAND, strahl.ort)


func _melde_hieb(t: Teilnehmer, was: int, ort: Vector3) -> void:
	for a: Teilnehmer in _menschen_drinnen():
		if a != t:
			Netz.sende_fremdhieb(a.kennung, t.nr, _takt, was, ort)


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
	var verloren: float = minf(opfer.leben, schuss.schaden)
	opfer.leben -= verloren
	taeter.werte.zaehle_schaden(opfer.name, verloren)
	opfer.werte.erleide(taeter.name, verloren)
	opfer.heilt_ab = _takt + HEILEN_NACH
	if opfer.bot == null:
		Netz.sende_schaden(opfer.kennung, ceili(opfer.leben), schuss.schaden, taeter.spieler.auge())
	else:
		opfer.bot.sinne.spuere(taeter)
	if opfer.lebt():
		return
	schuss.umgefallen = true
	taeter.abschuesse += 1
	opfer.tode += 1
	taeter.werte.zaehle_abschuss(opfer.name, schuss.waffe, schuss.get("entfernung", 0.0))
	opfer.werte.zaehle_tod(taeter.name)
	opfer.wieder_ab = _takt + WIEDEREINSTIEG
	if taeter.team > 0:
		_punkte[taeter.team - 1] += 1
		_sende_raum()
	for a: Teilnehmer in _menschen_drinnen():
		Netz.sende_ausgeschaltet(a.kennung, taeter.nr, opfer.nr, schuss.kopf, schuss.waffe)
	var stand: int = _punkte[taeter.team - 1] if taeter.team > 0 else taeter.abschuesse
	if _spielart.abschuesse > 0 and stand >= _spielart.abschuesse:
		_beende_runde()
	_sende_leute()


func _steige_ein(t: Teilnehmer) -> void:
	var gegner: Array[Vector3] = []
	var freunde: Array[Vector3] = []
	for a: Teilnehmer in _drinnen():
		if a != t and a.lebt():
			(gegner if sind_gegner(a, t) else freunde).append(a.spieler.auge())
	# Die Schussnummer läuft weiter, sonst wiederholt sich die Streuung in jedem Leben
	var nummer: int = t.spieler.waffen.schussnummer
	t.spieler.waffen = Waffenregel.new(t.traegt)
	t.spieler.waffen.schussnummer = nummer
	t.spieler.waffen.platz = t.waffe
	t.spieler.waffen.vorrat_endlos = _karte.vorrat_endlos
	t.spieler.setze_an(_startwahl.waehle(_karte, gegner, _takt, freunde, t.team if not _laeuft() else 0))
	t.leben = Teilnehmer.LEBEN
	t.schutz_bis = maxi(_takt, _start) + SCHUTZ
	t.einstieg += 1
	t.verlauf.leere()
	if t.bot != null:
		t.bot.beginne()
		return
	Netz.sende_einstieg(t.kennung, t.einstieg, t.spieler.packe(), t.spieler.gier)


func _sende_staende(alle: Array[Teilnehmer]) -> void:
	for t: Teilnehmer in alle:
		if t.bot != null:
			continue
		var andere: Array[Lage] = []
		for a: Teilnehmer in alle:
			if a != t:
				andere.append(a.verlauf.bei(_takt))
		var stand: Array = t.spieler.packe() if t.lebt() else []
		Netz.sende_stand(t.kennung, _takt, t.letzte_nummer, t.einstieg, ceili(t.leben), stand, Lage.packe_alle(andere))


## Wie es den anderen geht, erfährt nur, wer gerade ausgeschieden ist, und auch dann nur von denen, denen er zusehen darf.
func _sende_beobachtungen() -> void:
	for t: Teilnehmer in _menschen_drinnen():
		if t.lebt():
			continue
		var leben: PackedByteArray = []
		for a: Teilnehmer in _drinnen():
			if a != t and a.lebt() and (t.team == 0 or a.team == t.team):
				leben.append_array([a.nr, ceili(a.leben)])
		Netz.sende_beobachtung(t.kennung, leben)


func _sende_leute() -> void:
	var liste: Array = []
	for t: Teilnehmer in _alle():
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
	t.nr = _freie_nr()
	t.name = _freier_name(Teilnehmer.saeubere_namen(angaben.get("name")))
	var waffen: Variant = angaben.get("waffen")
	if waffen is Array and waffen.size() == 2:
		t.waehle_waffen(waffen[0], waffen[1], angaben.get("waffe"))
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
	var tueren: PackedByteArray = []
	for tuer: Tuer in _karte.tueren:
		tueren.append(tuer.zustand + 1)
	Netz.sende_willkommen(kennung, t.startwert, ziele, tueren)
	if not t.eingeteilt:
		t.eingeteilt = true
		if _spielart.teams > 0:
			t.team = Mannschaft.seite(t, _teilnehmer.values(), _spielart.plaetze)
		_fuelle_auf()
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
		_pruefe_ob_alle_zurueck_wollen()
	_fuelle_auf()


## Einer geht ins Lager zurück, die anderen spielen weiter.
func _lass_hinaus(kennung: int) -> void:
	var t: Teilnehmer = _teilnehmer.get(kennung)
	if t == null or not t.ist_drin():
		return
	t.verlasse_runde()
	_pruefe_ob_leer()
	_pruefe_ob_alle_zurueck_wollen()
	_fuelle_auf()
	_sende_leute()


func _pruefe_ob_leer() -> void:
	if _phase != Phase.LAGER and _menschen_drinnen().is_empty() and not _sofort and not _allein:
		_kehre_ins_lager_zurueck()


# ---------- Lager und Runde ----------
## Im Lager heißt bereit: Es kann losgehen. Nach der Runde: zurück ins Lager, sobald alle das wollen.
func _merke_bereit(kennung: int, an: bool) -> void:
	if _phase == Phase.RUNDE:
		return
	_teilnehmer[kennung].bereit = an
	_sende_leute()
	_pruefe_ob_alle_zurueck_wollen()


func _pruefe_ob_alle_zurueck_wollen() -> void:
	if _phase == Phase.ENDE and _menschen_drinnen().all(func(t: Teilnehmer) -> bool: return t.bereit):
		_kehre_ins_lager_zurueck()


func _merke_waffen(kennung: int, haupt: int, pistole: int, platz: int) -> void:
	var t: Teilnehmer = _teilnehmer[kennung]
	var vorher: Array[int] = t.traegt
	t.waehle_waffen(haupt, pistole, platz)
	# Wo der Vorrat endlos ist, wird geübt. Da scheidet man nicht aus, also gibt es die Waffen sofort.
	if t.traegt != vorher and t.ist_drin() and t.lebt() and _karte.vorrat_endlos:
		_steige_ein(t)
	_sende_leute()


func _merke_team(kennung: int, team: int) -> void:
	if _phase == Phase.LAGER and team >= 0 and team <= 2:
		_teilnehmer[kennung].teamwunsch = team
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
	if Startargumente.wert(ARG_PLAETZE).is_valid_int():
		_spielart.plaetze = Startargumente.wert(ARG_PLAETZE).to_int()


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
	for t: Teilnehmer in _teilnehmer.values():
		t.abschuesse = 0
		t.tode = 0
		t.werte = Rundenwerte.new()
		t.bereit = false
		t.eingeteilt = true
		t.team = 0
	if _spielart.teams > 0:
		for t: Teilnehmer in _teilnehmer.values():
			t.team = Mannschaft.seite(t, _teilnehmer.values(), _spielart.plaetze)
	_bereite_vor()
	_sende_leute()
	_setze_phase(Phase.RUNDE)


func _bereite_vor() -> void:
	_startwahl = Startwahl.new()
	_tuer_frei_ab.clear()
	_sieger = 0
	_punkte = [0, 0]
	_start = -1 if _spielart.vorlauf > 0 else _takt
	# Erst wenn die Karte in der Physik steht, lassen sich Startplätze vergleichen
	_fuelle_auf.call_deferred()


## Das Startsignal zählt erst herunter, wenn alle geladen haben. Wer zu lange braucht, kommt nach.
func _warte_auf_alle() -> void:
	var fehlen: bool = _teilnehmer.values().any(func(t: Teilnehmer) -> bool: return t.eingeteilt and not t.ist_drin())
	if _menschen_drinnen().is_empty() and not _dauerhaft or (fehlen and _takt - _phase_seit < LADEN_HOECHSTENS):
		return
	_start = _takt + _spielart.vorlauf * Engine.physics_ticks_per_second
	for t: Teilnehmer in _drinnen():
		t.schutz_bis = _start + SCHUTZ
	_sende_raum()


## Hält die Zahl der Teilnehmer: Kommt ein Mensch, geht der schwächste Bot seiner Seite. Geht einer, kommt ein Bot.
## Ohne Teams gibt es nur die eine Seite 0.
func _fuelle_auf() -> void:
	if _phase != Phase.RUNDE:
		return
	for team: int in range(1, _spielart.teams + 1) if _spielart.teams > 0 else [0]:
		var bots: Array[Teilnehmer] = _bots.filter(func(b: Teilnehmer) -> bool: return b.team == team)
		bots.sort_custom(func(a: Teilnehmer, b: Teilnehmer) -> bool: return a.abschuesse > b.abschuesse)
		var fehlen: int = Mannschaft.fehlende_bots(team, _teilnehmer.values(), _spielart.plaetze) if team > 0 else Mannschaft.fehlende_bots_ohne_teams(_teilnehmer.values(), _spielart.plaetze)
		while bots.size() > fehlen:
			_entlasse_bot(bots.pop_back())
		for i: int in fehlen - bots.size():
			_hole_bot(team)
	_sende_leute()


func _hole_bot(team: int) -> void:
	var b: Teilnehmer = Teilnehmer.new()
	b.nr = _freie_nr()
	var name_bot: String = Bot.neuer_name(_bots.filter(func(a: Teilnehmer) -> bool: return a.team == team))
	b.name = _freier_name(name_bot)
	b.team = team
	var waffen: Array = Warenliste.FUER_BOTS.pick_random()
	b.waehle_waffen(Waffenregel.nummer_von(waffen[0]), Waffenregel.nummer_von(waffen[1]), 0)
	b.spieler = SPIELER.instantiate()
	add_child(b.spieler)
	b.bot = Bot.new(b, _karte, Bot.art_von(name_bot))
	_bots.append(b)
	_steige_ein(b)


func _entlasse_bot(b: Teilnehmer) -> void:
	_bots.erase(b)
	b.verlasse_runde()


func _beende_runde() -> void:
	_sieger = Spielart.siegerteam(_punkte) if _spielart.teams > 0 else Spielart.sieger(_drinnen().map(func(t: Teilnehmer) -> Array: return t.zeile()))
	for t: Teilnehmer in _teilnehmer.values():
		t.bereit = false
	_sende_leute()
	for t: Teilnehmer in _menschen_drinnen():
		Netz.sende_auswertung(t.kennung, t.werte.bilanz())
	_setze_phase(Phase.ENDE)


func _kehre_ins_lager_zurueck() -> void:
	for t: Teilnehmer in _teilnehmer.values():
		t.bereit = false
		t.verlasse_runde()
	while not _bots.is_empty():
		_entlasse_bot(_bots[0])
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
	var je_sekunde: float = Engine.physics_ticks_per_second
	if _phase == Phase.RUNDE and _spielart.dauer > 0:
		rest = _spielart.dauer - maxi(0, _takt - _start) / je_sekunde if _start >= 0 else float(_spielart.dauer)
	elif _phase == Phase.ENDE:
		rest = (_enddauer() - (_takt - _phase_seit)) / je_sekunde
	var anfuehrer: Teilnehmer = _anfuehrer()
	return {
		"karte": _kartenname, "spielart": String(_spielart.kennung), "phase": _phase, "rest": rest,
		"anfuehrer": anfuehrer.nr if anfuehrer != null else 0, "sieger": _sieger,
		"punkte": _punkte, "start_in": maxf(0.0, (_start - _takt) / je_sekunde) if _start >= 0 else -1.0,
	}


func _enddauer() -> int:
	return (_spielart.ehrung + _spielart.tabelle) * Engine.physics_ticks_per_second


func _setze_phase(neu: Phase) -> void:
	if neu == _phase:
		return
	_phase = neu
	_phase_seit = _takt
	_sende_raum()


func _sende_raum() -> void:
	for kennung: int in _teilnehmer:
		Netz.sende_raum(kennung, _raum())


func _freie_nr() -> int:
	var nr: int = 1
	while _mit_nr(nr) != null:
		nr += 1
	return nr


func _mit_nr(nr: int) -> Teilnehmer:
	for t: Teilnehmer in _alle():
		if t.nr == nr:
			return t
	return null


func _freier_name(wunsch: String) -> String:
	var namen: Array = _alle().map(func(t: Teilnehmer) -> String: return t.name)
	var name_neu: String = wunsch
	var i: int = 2
	while namen.has(name_neu):
		name_neu = "%s %d" % [wunsch.left(Teilnehmer.NAME_LAENGE - 3), i]
		i += 1
	return name_neu


func _melde_ziel(ziel: Ziel) -> void:
	for t: Teilnehmer in _menschen_drinnen():
		Netz.sende_ziel(t.kennung, ziel.kennung, ziel.steht)
