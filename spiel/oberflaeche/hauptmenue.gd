class_name Hauptmenue
extends Control
## Das Lager: Hauptmenü, Lobby und Treffpunkt nach der Runde. Drei Reiter, zu jedem fährt die Kamera an einen Ort,
## dazu die Neuigkeiten über das Zeichen oben rechts.
## Die Verbindung hält die Sitzung, hier wird nur gezeigt und gewählt. Was gilt, entscheidet der Server.

enum Seite { SPIELEN, AUSRUESTUNG, KARRIERE, NEUES }

## Tritt gleich nach dem Start bei: --verbinde=Adresse[:Port]
const ARG_VERBINDE: String = "--verbinde"
const FEHLERFARBE: Color = Color(1.0, 0.62, 0.5)
## So viele Zeilen passen in der Liste über die Karte mit dem neuesten Update.
const LEUTE_NEBEN_KARTE: int = 6
const BILDER_JE_SEKUNDE: int = 60
const ORTE: Dictionary[Seite, StringName] = {Seite.SPIELEN: &"portal", Seite.AUSRUESTUNG: &"werkbank", Seite.KARRIERE: &"tisch", Seite.NEUES: &"portal"}

## Steht nach dem Öffnen im Menü, zum Beispiel warum die Verbindung abgebrochen ist.
static var nachricht: String = ""
static var _argument_benutzt: bool = false

var _seite: Seite = Seite.SPIELEN
var _freunde_offen: bool = false
var _karte: int = 0
## Gewählte Spielart, solange man allein ist. In der Gruppe gilt die des Servers.
var _art: StringName = &""
## Alle gehen gerade durch das Portal.
var geht: bool = false
var _am_portal: bool = false
var _letzte_phase: Spielserver.Phase
var _schilder: Dictionary[int, Label] = {}
var _arten: Dictionary[StringName, Button] = {}
var _artgruppe: ButtonGroup = ButtonGroup.new()
var _teams: Array[Button] = []
var _shop: Shopfenster = Shopfenster.new()

@onready var _lager: Lager = %Lager
@onready var _reiter: Dictionary[Seite, Button] = {Seite.SPIELEN: %ReiterSpielen, Seite.AUSRUESTUNG: %ReiterAusruestung, Seite.KARRIERE: %ReiterKarriere}
@onready var _name: LineEdit = %Name
@onready var _adresse: LineEdit = %Adresse
@onready var _port: SpinBox = %Port
@onready var _spielen: Button = %Spielen
@onready var _meldung: Label = %Meldung
@onready var _liste: Lagerliste = %Lagerliste


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Engine.max_fps = BILDER_JE_SEKUNDE
	(%VersionText as Label).text = "Version " + Version.aktuell()
	_name.text = Einstellungen.spielername
	_name.max_length = Teilnehmer.NAME_LAENGE
	_adresse.text = Einstellungen.letzte_adresse
	_port.value = Einstellungen.port
	_verbinde_knoepfe()
	_baue_spielarten()
	_baue_teamwahl()
	_letzte_phase = Sitzung.phase()
	Sitzung.bereit.connect(_nimm_an)
	Sitzung.gescheitert.connect(_melde_fehler)
	Sitzung.leute_geaendert.connect(_zeige_leute)
	Sitzung.raum_geaendert.connect(_merke_raum)
	_lager.am_portal.connect(func() -> void:
		_am_portal = true
		_springe())
	_lager.zeige_waffe(Ausruestung.waffe_in_der_hand())
	(%Einstellungen as Control).hide()
	_melde("")
	_zeige_raum()
	_zeige_leute()
	_zeige_seite(Seite.SPIELEN)
	Weltensprung.raus()
	if Titelkarte.faellig:
		Titelkarte.faellig = false
		add_child(Titelkarte.new())
	if not nachricht.is_empty():
		_melde_fehler(nachricht)
		nachricht = ""
	var ziel: String = Startargumente.wert(ARG_VERBINDE)
	if not ziel.is_empty() and not _argument_benutzt:
		_argument_benutzt = true
		_adresse.text = ziel
		_tritt_bei.call_deferred()


func _exit_tree() -> void:
	Engine.max_fps = 0


func _verbinde_knoepfe() -> void:
	for seite: Seite in _reiter:
		_reiter[seite].pressed.connect(_zeige_seite.bind(seite))
	_spielen.pressed.connect(_druecke_spielen)
	(%MitFreunden as Button).pressed.connect(_oeffne_freunde.bind(true))
	(%Zurueck as Button).pressed.connect(_oeffne_freunde.bind(false))
	(%LagerVerlassen as Button).pressed.connect(_verlasse_lager)
	(%Eroeffnen as Button).pressed.connect(func() -> void: _suche("Dein Lager öffnet …", Sitzung.eroeffne.bind(int(_port.value), _eintrag().id, _eintrag().spielarten[0] if _eintrag().spielarten[0] != Spielart.FREI else Spielart.DUELL)))
	(%Beitreten as Button).pressed.connect(_tritt_bei)
	_adresse.text_submitted.connect(func(_text: String) -> void: _tritt_bei())
	(%Abbrechen as Button).pressed.connect(_brich_ab)
	(%KarteZurueck as Button).pressed.connect(_blaettere.bind(-1))
	(%KarteWeiter as Button).pressed.connect(_blaettere.bind(1))
	(%Einstellen as Button).pressed.connect(_oeffne_einstellungen.bind(true))
	(%EinstellungenFertig as Button).pressed.connect(_oeffne_einstellungen.bind(false))
	for knopf: Button in [%Neuigkeiten, %NeuesteKarte]:
		knopf.pressed.connect(_zeige_seite.bind(Seite.NEUES))
	(%Beenden as Button).pressed.connect(func() -> void: get_tree().quit())
	(%Ausruestung as Ausruestung).gewaehlt.connect(_waehle_waffen)
	(%Ausruestung as Ausruestung).will_in_den_shop.connect(_oeffne_shop)
	_shop.name = "Shopfenster"
	add_child(_shop)
	_shop.geschlossen.connect(_ordne)
	_shop.gewaehlt.connect(func() -> void:
		(%Ausruestung as Ausruestung).zeige()
		_waehle_waffen())


func _process(_dt: float) -> void:
	_setze_schilder()
	if Sitzung.phase() != Spielserver.Phase.LAGER and _in_gruppe():
		_beschrifte_knopf()


func _unhandled_input(ereignis: InputEvent) -> void:
	if geht:
		return
	if ereignis.is_action_pressed(&"ui_cancel"):
		if (%Einstellungen as Control).visible:
			_oeffne_einstellungen(false)
		elif Sitzung.zustand == Sitzung.Zustand.SUCHT:
			_brich_ab()
		elif _freunde_offen:
			_oeffne_freunde(false)
		else:
			_zeige_seite(Seite.SPIELEN)
	elif Einstellungsseite.bereich_fuer(ereignis) >= 0 and not _shop.visible:
		_springe_in_einstellungen(Einstellungsseite.bereich_fuer(ereignis) as Einstellungsseite.Bereich)
	elif ereignis.is_action_pressed(&"shop") and not (%Einstellungen as Control).visible:
		_zeige_seite(Seite.AUSRUESTUNG)
		_oeffne_shop()
	elif ereignis is InputEventKey and ereignis.is_pressed() and not ereignis.is_echo() and not (%Einstellungen as Control).visible:
		# Wie im alten Weltenwanderer blättern Q und E durch die Reiter
		match (ereignis as InputEventKey).physical_keycode:
			KEY_Q: _zeige_seite(maxi(0, _seite - 1) as Seite)
			KEY_E: _zeige_seite(mini(_reiter.size() - 1, _seite + 1) as Seite)


# ---------- Seiten ----------
func _zeige_seite(seite: Seite) -> void:
	if seite != _seite:
		_freunde_offen = false
	_seite = seite
	for s: Seite in _reiter:
		_reiter[s].set_pressed_no_signal(s == seite)
	_lager.fahre_zu(ORTE[seite])
	_ordne()
	if seite == Seite.NEUES:
		(%Neuigkeitenseite as Neuigkeitenseite).oeffne()


func _oeffne_freunde(an: bool) -> void:
	_freunde_offen = an
	_melde("")
	_ordne()
	if not an:
		_spielen.grab_focus()
	elif _name.text.is_empty():
		_name.grab_focus()
	else:
		(%Eroeffnen as Button).grab_focus()


func _oeffne_einstellungen(an: bool, bereich: Einstellungsseite.Bereich = Einstellungsseite.Bereich.GRAFIK) -> void:
	(%Einstellungen as Control).visible = an
	if an:
		(%Seite as Einstellungsseite).zeige(bereich)
		(%EinstellungenFertig as Button).grab_focus()
	else:
		(%Seite as Einstellungsseite).schliesse()
		(%Ausruestung as Ausruestung).zeige()


## F1, F3, F4 und F7 wie in der Runde
func _springe_in_einstellungen(bereich: Einstellungsseite.Bereich) -> void:
	var offen: bool = (%Einstellungen as Control).visible
	_oeffne_einstellungen(not offen or (%Seite as Einstellungsseite).aktiv != bereich, bereich)


## Was gerade zu sehen ist, hängt von Seite und Verbindung ab.
func _ordne() -> void:
	var gruppe: bool = _in_gruppe()
	var frei: bool = Sitzung.zustand == Sitzung.Zustand.AUS and not geht
	(%Spielseite as Control).visible = _seite == Seite.SPIELEN and not _freunde_offen and not geht
	(%Freunde as Control).visible = _seite == Seite.SPIELEN and _freunde_offen and not geht
	(%Verlauf as Control).visible = _seite == Seite.SPIELEN and not geht
	(%Ausruestung as Control).visible = _seite == Seite.AUSRUESTUNG and not geht and not _shop.visible
	(%Karriere as Control).visible = _seite == Seite.KARRIERE and not geht
	(%Neuigkeitenseite as Control).visible = _seite == Seite.NEUES and not geht
	(%VersionText as Control).visible = _seite != Seite.NEUES
	(%Kopf as Control).visible = not geht and not _shop.visible
	_liste.visible = _seite == Seite.SPIELEN and gruppe and not geht
	(%MitFreunden as Control).visible = not gruppe
	(%LagerVerlassen as Control).visible = gruppe
	for knopf: Button in [%MitFreunden, %Eroeffnen, %Beitreten]:
		knopf.disabled = not frei
	(%Abbrechen as Control).visible = Sitzung.zustand == Sitzung.Zustand.SUCHT and not geht
	_ordne_karte()
	_beschrifte_knopf()


## Das neueste Update weicht der Liste der Leute: erst ohne Bild, bei vielen ganz.
func _ordne_karte() -> void:
	var karte: Neuigkeitenkarte = %NeuesteKarte
	var gruppe: bool = _in_gruppe()
	karte.visible = _seite == Seite.SPIELEN and not geht and not Neuigkeiten.alle().is_empty() and not (gruppe and Sitzung.leute.size() > LEUTE_NEBEN_KARTE)
	karte.zeige_klein(gruppe)


## Ein großer Knopf, der immer das Nächste anbietet.
func _beschrifte_knopf() -> void:
	var titel: String = "Spielen"
	var zeile: String = "Allein mit Bots" if Spielart.finde(_art).plaetze > 0 else "Allein"
	var an: bool = Sitzung.zustand == Sitzung.Zustand.AUS
	if _in_gruppe():
		an = true
		var andere: Array = Sitzung.leute.filter(func(t: Array) -> bool: return t[Teilnehmer.Spalte.NR] != Sitzung.raum.anfuehrer)
		var bereit: int = andere.filter(func(t: Array) -> bool: return t[Teilnehmer.Spalte.BEREIT]).size()
		var ich: Array = Sitzung.zeile_von(Sitzung.nr)
		match Sitzung.phase():
			Spielserver.Phase.RUNDE:
				titel = "Mitspielen"
				zeile = "Die Runde läuft schon" + (", noch %s" % Anzeige.zeit(Sitzung.restzeit()) if Sitzung.restzeit() >= 0.0 else "")
			Spielserver.Phase.ENDE:
				titel = "Gleich"
				zeile = "Die Runde ist vorbei, alle kommen zurück"
				an = false
			Spielserver.Phase.LAGER when Sitzung.fuehrt_an():
				titel = "Starten"
				zeile = "Noch ist niemand da" if andere.is_empty() else "Alle sind bereit" if bereit == andere.size() else "%d von %d bereit" % [bereit, andere.size()]
			_:
				var fertig: bool = not ich.is_empty() and ich[Teilnehmer.Spalte.BEREIT]
				titel = "Du bist bereit" if fertig else "Bereit"
				zeile = "%s startet die Runde" % Sitzung.name_von(Sitzung.raum.anfuehrer)
	(%SpielenTitel as Label).text = titel
	(%SpielenZeile as Label).text = zeile
	_spielen.disabled = not an


func _in_gruppe() -> bool:
	return Sitzung.zustand == Sitzung.Zustand.VERBUNDEN and not Sitzung.ist_allein


# ---------- Karte und Spielart ----------
func _eintrag() -> Kartenliste.Eintrag:
	return Kartenliste.alle[_karte]


func _baue_spielarten() -> void:
	for kennung: StringName in Spielart.ALLE:
		var art: Spielart = Spielart.finde(kennung)
		var kachel: Button = Button.new()
		kachel.theme_type_variation = &"Kachel"
		kachel.toggle_mode = true
		kachel.button_group = _artgruppe
		kachel.text = art.anzeigename
		kachel.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		kachel.custom_minimum_size.x = 200
		kachel.pressed.connect(func() -> void: _waehle_art(art.kennung))
		%Spielarten.add_child(kachel)
		_arten[kennung] = kachel


## Nur für Spielarten mit Teams, solange alle noch im Lager stehen
func _baue_teamwahl() -> void:
	var gruppe: ButtonGroup = ButtonGroup.new()
	for team: int in 3:
		var kachel: Button = Button.new()
		kachel.theme_type_variation = &"Kachel"
		kachel.toggle_mode = true
		kachel.button_group = gruppe
		kachel.text = ["Zusammen", "Team 1", "Team 2"][team]
		kachel.pressed.connect(Netz.waehle_team.bind(team))
		%Teamwahl.add_child(kachel)
		_teams.append(kachel)


func _waehle_art(kennung: StringName) -> void:
	_art = kennung
	if _in_gruppe():
		Netz.waehle_raum(_eintrag().id, kennung)
	else:
		_zeige_raum()


func _blaettere(um: int) -> void:
	_karte = posmod(_karte + um, Kartenliste.alle.size())
	if _in_gruppe():
		var arten: Array[StringName] = _eintrag().spielarten
		var jetzt: StringName = StringName(Sitzung.raum.get("spielart", ""))
		Netz.waehle_raum(_eintrag().id, jetzt if arten.has(jetzt) else arten[0])
	_zeige_raum()


func _zeige_raum() -> void:
	var gruppe: bool = _in_gruppe()
	for i: int in Kartenliste.alle.size():
		if gruppe and Kartenliste.alle[i].id == Sitzung.raum.get("karte", ""):
			_karte = i
	var e: Kartenliste.Eintrag = _eintrag()
	var waehlt: bool = not gruppe or (Sitzung.fuehrt_an() and Sitzung.phase() == Spielserver.Phase.LAGER)
	(%Karte as Label).text = e.anzeigename
	(%Beschreibung as Label).text = e.beschreibung
	(%Wechsler as Control).visible = Kartenliste.alle.size() > 1 and waehlt
	(%KartenNr as Label).text = "%d / %d" % [_karte + 1, Kartenliste.alle.size()]
	var arten: Array[StringName] = e.spielarten.filter(func(kennung: StringName) -> bool: return gruppe or Spielart.finde(kennung).allein)
	if not arten.has(_art):
		_art = arten[0]
	var art: Spielart = Sitzung.spielart() if gruppe else Spielart.finde(_art)
	(%Teamwahl as Control).visible = gruppe and art != null and art.teams > 0 and Sitzung.phase() == Spielserver.Phase.LAGER
	for kennung: StringName in _arten:
		_arten[kennung].visible = arten.has(kennung) and (waehlt or (art != null and art.kennung == kennung))
		_arten[kennung].disabled = not waehlt
		_arten[kennung].set_pressed_no_signal(art != null and art.kennung == kennung)
	(%Regel as Label).text = art.beschreibung if art != null else ""
	_lager.zeige_welt(e.bild(), e.farbe)
	_faerbe(e.farbe)
	_ordne()


## Knöpfe, Reiter und Zeichen leuchten im Licht der Karte.
func _faerbe(farbe: Color) -> void:
	for fund: Array in [[&"normal", &"KnopfGross"], [&"pressed", &"KnopfGross"]]:
		(get_theme_stylebox(fund[0], fund[1]) as StyleBoxFlat).bg_color = farbe
	(get_theme_stylebox(&"hover", &"KnopfGross") as StyleBoxFlat).bg_color = farbe.lerp(Color.WHITE, 0.3)
	for fund: Array in [[&"pressed", &"Reiter"], [&"pressed", &"Kachel"], [&"focus", &"Button"]]:
		(get_theme_stylebox(fund[0], fund[1]) as StyleBoxFlat).border_color = farbe
	(%Zeichen as TextureRect).texture = Symbole.zeichen(farbe, 50)
	(%Neuigkeiten as Button).icon = Symbole.symbol(&"neuigkeiten", farbe)
	(%Neuigkeitenseite as Neuigkeitenseite).faerbe(farbe)
	(%NeuesteKarte as Neuigkeitenkarte).faerbe(farbe)
	(%Einstellen as Button).icon = Symbole.symbol(&"einstellungen", farbe)
	(%Beenden as Button).icon = Symbole.symbol(&"beenden", farbe)
	for kennung: StringName in _arten:
		_arten[kennung].icon = Symbole.symbol(kennung, farbe)


func _oeffne_shop() -> void:
	_shop.oeffne("Damit gehst du in die nächste Runde")
	_ordne()


func _waehle_waffen() -> void:
	_lager.zeige_waffe(Ausruestung.waffe_in_der_hand())
	if _in_gruppe():
		Ausruestung.schicke()
	else:
		_zeige_leute()


# ---------- Leute ----------
func _zeige_leute() -> void:
	if geht:
		return
	var da: Array = [[Sitzung.nr, Ausruestung.waffe_in_der_hand()]]
	if _in_gruppe():
		for t: Array in Sitzung.leute:
			if t[Teilnehmer.Spalte.NR] != Sitzung.nr and not t[Teilnehmer.Spalte.DRIN]:
				da.append([t[Teilnehmer.Spalte.NR], t[Teilnehmer.Spalte.WAFFE]])
		_liste.zeige()
		var ich: Array = Sitzung.zeile_von(Sitzung.nr)
		for team: int in _teams.size():
			_teams[team].set_pressed_no_signal(not ich.is_empty() and ich[Teilnehmer.Spalte.WUNSCH] == team)
	_lager.zeige_leute(da)
	_ordne_karte()
	_beschrifte_knopf()


## Namen unter den Figuren. Wer allein ist, braucht keinen.
func _setze_schilder() -> void:
	var gewollt: Array = Sitzung.leute if _in_gruppe() and _seite == Seite.SPIELEN and not geht else []
	for schild: Label in _schilder.values():
		schild.hide()
	for t: Array in gewollt:
		var nr: int = t[Teilnehmer.Spalte.NR]
		var ort: Vector2 = _lager.schildort(nr)
		if ort == Vector2.INF:
			continue
		if not _schilder.has(nr):
			var neu: Label = Label.new()
			neu.theme_type_variation = &"Leise"
			neu.add_theme_constant_override(&"outline_size", 6)
			neu.add_theme_color_override(&"font_outline_color", Color(0.01, 0.03, 0.04, 0.7))
			neu.add_theme_color_override(&"font_color", Color.WHITE)
			%Schilder.add_child(neu)
			_schilder[nr] = neu
		var schild: Label = _schilder[nr]
		schild.text = t[Teilnehmer.Spalte.NAME]
		schild.modulate = Lagerliste.GRUEN if t[Teilnehmer.Spalte.BEREIT] else Color.WHITE
		schild.reset_size()
		schild.position = (ort - Vector2(schild.size.x * 0.5, 0.0)).round()
		schild.show()


# ---------- Verbinden ----------
func _druecke_spielen() -> void:
	if not _in_gruppe():
		_merke_eingaben()
		_melde("")
		Sitzung.spiele_allein(_eintrag().id, _art)
		_gehe()
		return
	match Sitzung.phase():
		Spielserver.Phase.RUNDE:
			_gehe()
		Spielserver.Phase.LAGER when Sitzung.fuehrt_an():
			Netz.starte_runde()
		Spielserver.Phase.LAGER:
			Netz.melde_bereit(not Sitzung.zeile_von(Sitzung.nr)[Teilnehmer.Spalte.BEREIT])


func _tritt_bei() -> void:
	var ziel: String = _adresse.text.strip_edges()
	if ziel.is_empty():
		_melde_fehler("Bitte zuerst die Adresse eintragen, die dir dein Freund geschickt hat.")
		_adresse.grab_focus()
		return
	_suche("Suche das Lager …", Sitzung.tritt_bei.bind(ziel))


func _suche(text: String, was: Callable) -> void:
	if Sitzung.zustand != Sitzung.Zustand.AUS:
		return
	_merke_eingaben()
	_melde(text)
	was.call()
	_ordne()


func _merke_eingaben() -> void:
	Einstellungen.spielername = _name.text.strip_edges()
	Einstellungen.letzte_adresse = _adresse.text.strip_edges()
	Einstellungen.port = int(_port.value)
	Einstellungen.speichere()


func _nimm_an() -> void:
	_letzte_phase = Sitzung.phase()
	if geht:
		_springe()
		return
	_freunde_offen = false
	_melde("")
	_zeige_raum()
	_zeige_leute()
	_spielen.grab_focus()


func _brich_ab() -> void:
	Sitzung.beende()
	_melde("")
	_zeige_raum()
	_zeige_leute()


func _verlasse_lager() -> void:
	_brich_ab()
	_spielen.grab_focus()


func _melde_fehler(grund: String) -> void:
	geht = false
	_am_portal = false
	_lager.bleibe_da()
	_melde(grund, FEHLERFARBE)
	_zeige_raum()
	_zeige_leute()


func _melde(text: String, farbe: Color = Color.WHITE) -> void:
	_meldung.text = text
	_meldung.modulate = farbe
	(%Meldungsfeld as Control).visible = not text.is_empty()


# ---------- Durch das Portal ----------
func _merke_raum() -> void:
	var phase: Spielserver.Phase = Sitzung.phase()
	var beginnt: bool = phase == Spielserver.Phase.RUNDE and _letzte_phase == Spielserver.Phase.LAGER
	_letzte_phase = phase
	if _in_gruppe():
		_zeige_raum()
		_zeige_leute()
		if beginnt and not geht:
			_gehe()


## Alle gehen los. Geladen wird schon unterwegs.
func _gehe() -> void:
	(%Einstellungen as Control).hide()
	_shop.hide()
	_merke_eingaben()
	_melde("")
	geht = true
	Musik.portal()
	_am_portal = false
	_ordne()
	Weltensprung.bereite_runde_vor(_eintrag().id)
	_lager.gehe_hindurch()


## Weiter erst, wenn die Figuren am Portal sind und der Server geantwortet hat.
func _springe() -> void:
	if not geht or not _am_portal or Sitzung.zustand != Sitzung.Zustand.VERBUNDEN or Weltensprung.aktiv:
		return
	Weltensprung.in_die_runde(_eintrag(), Sitzung.spielart().anzeigename, _lager.portalmitte() / get_viewport_rect().size)
