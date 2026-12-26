class_name Anzeige
extends CanvasLayer
## Anzeige beim Spielen: Fadenkreuz, Leben, Munition, Treffer, wer wen ausgeschaltet hat, Tabelle.

const INFO_DAUER: float = 3.0
## In dieser Zeit zählen Treffer auf denselben Gegner in eine Schadenszahl.
const ZAHL_DAUER: float = 0.75
const FOLGE_DAUER: float = 4.5
const VERLAUF_DAUER: float = 6.0
const VERLAUF_ZEILEN: int = 5
const WARNUNG: Color = Color(1.0, 0.42, 0.3)
const EIGEN: Color = Color(1.0, 0.86, 0.5)

## Man sieht einem anderen zu: Die eigenen Werte sind weg, seine zeigt die Zuschauerleiste.
var schaut: bool = false

var _info_rest: float = 0.0
var _zahl_rest: float = 0.0
var _zahl_summe: int = 0
var _zahl_opfer: int = 0
var _zahl_ort: Vector3
var _folge: int = 0
var _folge_rest: float = 0.0
var _wieder_in: float = 0.0
var _ausgeschieden: bool = false

@onready var fadenkreuz: Fadenkreuz = %Fadenkreuz
@onready var schaden: Schadensanzeige = %Schaden
@onready var _spielfeld: Control = %Spielfeld
@onready var _waffe: Label = %Waffe
@onready var _magazin: Label = %Magazin
@onready var _vorrat: Label = %Vorrat
@onready var _leben: Label = %Leben
@onready var _balken: ProgressBar = %Balken
@onready var _info: Label = %Info
@onready var _zahl: Label = %Zahl
@onready var _verlauf: VBoxContainer = %Verlauf
@onready var _hinweis: Label = %Hinweis
@onready var _aus: Control = %Aus
@onready var _aus_titel: Label = %AusTitel
@onready var _aus_zeit: Label = %AusZeit
@onready var _tabelle: Control = %Tabelle
@onready var _liste: GridContainer = %Liste
@onready var _ergebnis: Label = %Ergebnis
@onready var _ergebnis_zeit: Label = %ErgebnisZeit
@onready var _uhr: Label = %Uhr
@onready var _rang: Label = %Rang
@onready var _teamstand: Control = %Teamstand
@onready var _mitte: Control = %Mitte
@onready var _handgriff: Label = %Handgriff


func _ready() -> void:
	_info.text = ""
	_zahl.hide()
	_aus.hide()
	_tabelle.hide()
	_spielfeld.hide()
	_teamstand.hide()
	(%Wir as Label).modulate = Mitspieler.FREUND
	(%Gegner as Label).modulate = Mitspieler.GEGNER
	fadenkreuz.hide()
	Sitzung.leute_geaendert.connect(_merke_leute)
	Sitzung.raum_geaendert.connect(_zeige_punkte)
	_merke_leute()


func steige_ein() -> void:
	_ausgeschieden = false
	_aus.hide()
	schaden.leere()


func scheide_aus(taeter: String) -> void:
	_ausgeschieden = true
	_wieder_in = Spielserver.WIEDEREINSTIEG / float(Engine.physics_ticks_per_second)
	_aus_titel.text = "%s hat dich ausgeschaltet" % taeter
	_aus.show()


## Ergebnis eines Schusses vom Server. ort = wo die Schadenszahl erscheint.
func zeige_schuss(schuss: Dictionary, ort: Vector3) -> void:
	if schuss.has("geschuetzt"):
		_zeige_info("Gerade eingestiegen, noch geschützt", Color.WHITE)
		return
	if not schuss.has("ziel") and not schuss.has("opfer"):
		return
	fadenkreuz.zeige_treffer(schuss.kopf, schuss.has("umgefallen"))
	Klang.spiele(trefferklang(schuss), self, -12.0, 0.0, Klang.BUS_TROCKEN)
	if schuss.has("ziel"):
		_zeige_info(beschreibe(schuss), Color.WHITE)
		return
	if _zahl_opfer != schuss.opfer or _zahl_rest <= 0.0:
		_zahl_summe = 0
	_zahl_opfer = schuss.opfer
	_zahl_summe += schuss.schaden
	_zahl_ort = ort
	_zahl_rest = ZAHL_DAUER
	_zahl.text = str(_zahl_summe)
	_zahl.modulate = Fadenkreuz.FARBEN[fadenkreuz.art]
	if schuss.has("umgefallen"):
		_folge = _folge + 1 if _folge_rest > 0.0 else 1
		_folge_rest = FOLGE_DAUER
		var zeile: String = "%s ausgeschaltet" % Sitzung.name_von(schuss.opfer)
		_zeige_info(zeile if _folge < 2 else "%s   %d in Folge" % [zeile, _folge], EIGEN)


func zeige_schaden(hoehe: int, von: Vector3) -> void:
	schaden.zeige(hoehe, von)


func melde_ausgeschaltet(taeter: int, opfer: int, kopf: bool, platz: int) -> void:
	var waffe: Waffendaten = Waffenregel.WAFFEN[clampi(platz, 0, Waffenregel.WAFFEN.size() - 1)]
	var zeile: HBoxContainer = HBoxContainer.new()
	zeile.alignment = BoxContainer.ALIGNMENT_END
	zeile.add_theme_constant_override(&"separation", 14)
	for teil: Array in [
		[Sitzung.name_von(taeter), farbe_von(taeter)], [waffe.anzeigename + (", Kopf" if kopf else ""), Color.WHITE], [Sitzung.name_von(opfer), farbe_von(opfer)]
	]:
		var wort: Label = Label.new()
		wort.label_settings = _info.label_settings
		wort.text = teil[0]
		wort.modulate = teil[1]
		zeile.add_child(wort)
	_verlauf.add_child(zeile)
	if _verlauf.get_child_count() > VERLAUF_ZEILEN:
		_verlauf.get_child(0).free()
	var weg: Tween = zeile.create_tween()
	weg.tween_property(zeile, "modulate:a", 0.0, 0.5).set_delay(VERLAUF_DAUER)
	weg.tween_callback(zeile.queue_free)


## Man selbst golden, Freunde blau, Gegner rot. Ohne Teams sind alle anderen weiß.
static func farbe_von(nr: int) -> Color:
	if nr == Sitzung.nr:
		return EIGEN
	if Sitzung.team() == 0:
		return Color.WHITE
	return Mitspieler.FREUND if Sitzung.ist_freund(nr) else Mitspieler.GEGNER


static func trefferklang(schuss: Dictionary) -> StringName:
	if schuss.has("umgefallen"):
		return &"treffer_kill"
	return &"treffer_kopf" if schuss.kopf else &"treffer_leben"


static func beschreibe(schuss: Dictionary) -> String:
	var teile: PackedStringArray = []
	if schuss.has("ringe"):
		teile.append("%d Ringe" % schuss.ringe if schuss.ringe != 1 else "1 Ring")
	else:
		teile.append("Kopftreffer" if schuss.kopf else "Treffer")
	teile.append("%d Schaden" % schuss.schaden)
	teile.append("%d m" % roundi(schuss.entfernung))
	if schuss.has("umgefallen"):
		teile.append("ausgeschaltet")
	return "   ".join(teile)


func bild(dt: float, runde: Runde) -> void:
	var wer: Steuerung = runde.steuerung
	_spielfeld.show()
	# Beim Zuschauen und neben der Endtabelle stören die eigenen Werte nur
	var vorbei: bool = Sitzung.phase() == Spielserver.Phase.ENDE
	($Spielfeld/Lebensfeld as Control).visible = not schaut and not vorbei
	($Spielfeld/Munition as Control).visible = not schaut and not vorbei
	_verlauf.visible = not vorbei
	_aus.visible = _ausgeschieden and not schaut
	fadenkreuz.visible = not _ausgeschieden and not vorbei
	_zeige_waffe(wer.spieler.waffen)
	_leben.text = str(runde.leben)
	_leben.modulate = WARNUNG if runde.leben <= 35 else Color.WHITE
	_balken.value = runde.leben
	_balken.modulate = _leben.modulate
	schaden.bild(dt, wer.kamera.global_transform, 0.0 if schaut or vorbei else 1.0 - runde.leben / Teilnehmer.LEBEN)
	_info_rest = maxf(0.0, _info_rest - dt)
	_info.modulate.a = clampf(_info_rest * 2.0, 0.0, 1.0)
	_folge_rest = maxf(0.0, _folge_rest - dt)
	_zeige_zahl(dt, wer.kamera)
	if _ausgeschieden:
		_wieder_in = maxf(0.0, _wieder_in - dt)
		_aus_zeit.text = "Weiter geht es in %d" % maxi(1, ceili(_wieder_in))
	_zeige_rundenstand(wer.bedienbar)
	_zeige_handgriff(runde)

	var halb: float = fadenkreuz.size.y * 0.5
	var winkel: float = wer.spieler.waffen.streuwinkel(wer.spieler.bewegung.zustand)
	var weit: float = halb * tan(deg_to_rad(winkel)) / tan(deg_to_rad(wer.kamera.fov) * 0.5)
	fadenkreuz.abstand = lerpf(fadenkreuz.abstand, weit, 1.0 - exp(-20.0 * dt))
	fadenkreuz.deckkraft = 1.0 - smoothstep(0.0, 0.6, wer.sicht.zielen)


func _zeige_rundenstand(bedienbar: bool) -> void:
	var vorbei: bool = Sitzung.phase() == Spielserver.Phase.ENDE
	var rest: float = Sitzung.restzeit()
	_uhr.visible = rest >= 0.0 and not vorbei
	_uhr.text = zeit(minf(rest, Sitzung.spielart().dauer) if Sitzung.startsignal() != 0.0 else rest)
	_uhr.modulate = WARNUNG if rest < 30.0 else Color.WHITE
	var teams: bool = Sitzung.mit_teams()
	_rang.visible = _uhr.visible and not teams
	_teamstand.visible = _uhr.visible and teams
	# Erst steht groß da, wer gewonnen hat, danach kommt die Tabelle
	var ehrung: bool = vorbei and rest > Sitzung.spielart().tabelle
	_zeige_mitte(ehrung)
	_ergebnis.visible = vorbei
	_ergebnis_zeit.visible = vorbei
	_ergebnis_zeit.text = "Zurück ins Lager in %d" % ceili(rest)
	_tabelle.visible = (vorbei and not ehrung) or (Input.is_action_pressed(&"tabelle") and bedienbar)
	# Rechts daneben steht die eigene Auswertung
	_tabelle.offset_left = -Rundenende.PLATZ * 0.5 if vorbei else 0.0
	_tabelle.offset_right = _tabelle.offset_left
	if vorbei:
		_ergebnis.text = endstand()
		_aus.hide()


## Vor dem Start die Spielart und der Countdown, am Ende Sieg oder Niederlage
func _zeige_mitte(ehrung: bool) -> void:
	var signal_in: float = Sitzung.startsignal()
	_mitte.visible = ehrung or signal_in != 0.0
	if ehrung:
		(%MitteTitel as Label).text = "Unentschieden" if Sitzung.raum.sieger == 0 else "Sieg" if Sitzung.hat_gewonnen() else "Niederlage"
		(%MitteTitel as Label).modulate = Color.WHITE if Sitzung.raum.sieger == 0 else Mitspieler.FREUND if Sitzung.hat_gewonnen() else Mitspieler.GEGNER
		(%MitteZeile as Label).text = "%d zu %d     Am meisten: %s" % (punkte() + [bester()])
	elif signal_in != 0.0:
		(%MitteTitel as Label).modulate = Color.WHITE
		(%MitteTitel as Label).text = str(ceili(signal_in)) if signal_in > 0.0 else Sitzung.spielart().anzeigename
		(%MitteZeile as Label).text = Sitzung.spielart().beschreibung if signal_in > 0.0 else "Gleich geht es los, die anderen laden noch"


func _zeige_handgriff(runde: Runde) -> void:
	var tuer: Tuer = runde.karte.tuer_bei(runde.spieler.bewegung.zustand.ort) if not _ausgeschieden and runde.steuerung.bedienbar else null
	_handgriff.visible = tuer != null and Sitzung.phase() == Spielserver.Phase.RUNDE
	if _handgriff.visible:
		_handgriff.text = "E   Tür %s" % ("öffnen" if tuer.zustand == 0 else "schließen")


func _zeige_punkte() -> void:
	if not Sitzung.mit_teams():
		return
	(%Wir as Label).text = "Wir  %d" % punkte()[0]
	(%Gegner as Label).text = "%d  Gegner" % punkte()[1]
	(%Bis as Label).text = "bis %d" % Sitzung.spielart().abschuesse


## Punkte des eigenen und des anderen Teams
static func punkte() -> Array:
	var p: Array = Sitzung.raum.get("punkte", [0, 0])
	return p if Sitzung.team() < 2 else [p[1], p[0]]


static func bester() -> String:
	var leute: Array = Sitzung.leute.filter(func(t: Array) -> bool: return t[Teilnehmer.Spalte.DRIN])
	if leute.is_empty():
		return ""
	leute.sort_custom(Spielart.vor)
	var anzahl: int = leute[0][Teilnehmer.Spalte.ABSCHUESSE]
	return "%s mit %d %s" % [leute[0][Teilnehmer.Spalte.NAME], anzahl, "Abschuss" if anzahl == 1 else "Abschüssen"]


## Ergebnis der letzten Runde in einem Satz
static func endstand() -> String:
	var sieger: int = Sitzung.raum.get("sieger", 0)
	if not Sitzung.mit_teams():
		return ergebnis(sieger, Sitzung.nr, Sitzung.name_von(sieger))
	if sieger == 0:
		return "Unentschieden"
	return "Dein Team hat gewonnen" if Sitzung.hat_gewonnen() else "Das andere Team hat gewonnen"


static func zeit(sekunden: float) -> String:
	var s: int = ceili(maxf(0.0, sekunden))
	return "%d:%02d" % [floori(s / 60.0), s % 60]


static func ergebnis(sieger: int, ich: int, name_sieger: String) -> String:
	if sieger == 0:
		return "Unentschieden"
	return "Du hast gewonnen" if sieger == ich else "%s hat gewonnen" % name_sieger


## Eigene Abschüsse und die des Besten unter den anderen
static func rang(leute: Array, ich: int, ziel: int) -> String:
	var teile: PackedStringArray = []
	var andere: Array = leute.filter(func(t: Array) -> bool: return t[Teilnehmer.Spalte.NR] != ich and t[Teilnehmer.Spalte.DRIN])
	for t: Array in leute:
		if t[Teilnehmer.Spalte.NR] == ich:
			teile.append("Du %d" % t[Teilnehmer.Spalte.ABSCHUESSE])
	if not andere.is_empty():
		andere.sort_custom(Spielart.vor)
		teile.append("%s %d" % [andere[0][Teilnehmer.Spalte.NAME], andere[0][Teilnehmer.Spalte.ABSCHUESSE]])
	if ziel > 0:
		teile.append("Ziel %d" % ziel)
	return "     ".join(teile)


func _zeige_waffe(waffen: Waffenregel) -> void:
	_waffe.text = waffen.waffe().anzeigename
	_magazin.text = str(waffen.magazine[waffen.platz])
	_magazin.modulate = WARNUNG if waffen.magazine[waffen.platz] * 4 <= waffen.waffe().magazin else Color.WHITE
	var vorrat: String = "∞" if waffen.vorrat_endlos else str(waffen.vorraete[waffen.platz])
	_vorrat.text = "lädt nach" if waffen.laedt() else "/ " + vorrat


## Die Zahl steht rechts neben dem Kopf des Getroffenen und steigt leicht auf.
func _zeige_zahl(dt: float, kamera: Camera3D) -> void:
	_zahl_rest = maxf(0.0, _zahl_rest - dt)
	_zahl.visible = _zahl_rest > 0.0 and not kamera.is_position_behind(_zahl_ort)
	if _zahl.visible:
		var vorbei: float = 1.0 - _zahl_rest / ZAHL_DAUER
		_zahl.modulate.a = 1.0 - smoothstep(0.6, 1.0, vorbei)
		_zahl.position = kamera.unproject_position(_zahl_ort) + Vector2(46.0, -16.0 - 16.0 * vorbei)


func _zeige_info(text: String, farbe: Color) -> void:
	_info.text = text
	_info.modulate = farbe
	_info_rest = INFO_DAUER


func _merke_leute() -> void:
	var einladung: PackedStringArray = Sitzung.einladung() if Sitzung.leute.size() < 2 else PackedStringArray()
	_hinweis.visible = not einladung.is_empty()
	_hinweis.text = "Noch ist niemand da. Freunde treten bei mit\n" + "\n".join(einladung)
	for kind: Node in _liste.get_children():
		kind.queue_free()
	for titel: String in ["Name", "Abschüsse", "Tode", "Ping"]:
		_schreibe_zelle(titel, Color(1, 1, 1, 0.55))
	var art: Spielart = Sitzung.spielart()
	_rang.text = rang(Sitzung.leute, Sitzung.nr, art.abschuesse if art != null else 0)
	var leute: Array = Sitzung.leute.filter(func(t: Array) -> bool: return t[Teilnehmer.Spalte.DRIN])
	# Das eigene Team steht oben
	leute.sort_custom(func(a: Array, b: Array) -> bool:
		if a[Teilnehmer.Spalte.TEAM] != b[Teilnehmer.Spalte.TEAM]:
			return a[Teilnehmer.Spalte.TEAM] == Sitzung.team()
		return Spielart.vor(a, b))
	_zeige_punkte()
	for t: Array in leute:
		var farbe: Color = farbe_von(t[Teilnehmer.Spalte.NR])
		for wert: Variant in [t[1], t[2], t[3], "Bot" if t[Teilnehmer.Spalte.BOT] else "%d ms" % t[4]]:
			_schreibe_zelle(str(wert), farbe)


func _schreibe_zelle(text: String, farbe: Color) -> void:
	var zelle: Label = Label.new()
	zelle.text = text
	zelle.modulate = farbe
	zelle.custom_minimum_size.x = 110
	if _liste.get_child_count() % 4 == 0:
		zelle.custom_minimum_size.x = 260
	else:
		zelle.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_liste.add_child(zelle)
